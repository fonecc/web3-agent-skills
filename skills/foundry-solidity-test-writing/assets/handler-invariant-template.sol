// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";

/// @dev Local exact-transfer asset with fixed supply. Only the operations used by the suite are modeled.
contract InvariantTemplateAsset {
    mapping(address account => uint256 balance) public balanceOf;
    mapping(address owner => mapping(address spender => uint256 amount)) public allowance;
    uint256 public immutable totalSupply;

    constructor(address[3] memory holders, uint256 funding) {
        for (uint256 i; i < holders.length; ++i) {
            balanceOf[holders[i]] = funding;
        }
        totalSupply = funding * holders.length;
    }

    function approve(address spender, uint256 amount) external {
        allowance[msg.sender][spender] = amount;
    }

    function transfer(address recipient, uint256 amount) external {
        _transfer(msg.sender, recipient, amount);
    }

    function transferFrom(address owner, address recipient, uint256 amount) external {
        allowance[owner][msg.sender] -= amount;
        _transfer(owner, recipient, amount);
    }

    function _transfer(address from, address to, uint256 amount) internal {
        balanceOf[from] -= amount;
        balanceOf[to] += amount;
    }
}

/// @dev A one-to-one claims ledger with no fees, yield, or external actors.
contract InvariantTemplateVault {
    error ZeroAmount();
    error InsufficientClaim(address account, uint256 requested, uint256 available);

    event Deposited(address indexed account, uint256 assets);
    event Withdrawn(address indexed account, uint256 assets);

    InvariantTemplateAsset public immutable asset;
    mapping(address account => uint256 amount) public claimOf;
    uint256 public totalClaims;

    constructor(InvariantTemplateAsset asset_) {
        asset = asset_;
    }

    function deposit(uint256 amount) external {
        if (amount == 0) revert ZeroAmount();
        asset.transferFrom(msg.sender, address(this), amount);
        claimOf[msg.sender] += amount;
        totalClaims += amount;
        emit Deposited(msg.sender, amount);
    }

    function withdraw(uint256 amount) external {
        if (amount == 0) revert ZeroAmount();
        uint256 available = claimOf[msg.sender];
        if (amount > available) revert InsufficientClaim(msg.sender, amount, available);
        claimOf[msg.sender] = available - amount;
        totalClaims -= amount;
        asset.transfer(msg.sender, amount);
        emit Withdrawn(msg.sender, amount);
    }
}

contract VaultTemplateHandler is Test {
    event Deposited(address indexed account, uint256 assets);
    event Withdrawn(address indexed account, uint256 assets);

    struct Balances {
        uint256 accountAssets;
        uint256 vaultAssets;
        uint256 accountClaim;
        uint256 totalClaims;
    }

    InvariantTemplateAsset public immutable asset;
    InvariantTemplateVault public immutable vault;
    address[3] private actors;

    uint256 public ghostDeposited;
    uint256 public ghostWithdrawn;
    uint256 public depositAttempts;
    uint256 public withdrawAttempts;
    uint256 public depositCount;
    uint256 public withdrawCount;
    uint256 public skippedDeposits;
    uint256 public skippedWithdrawals;

    constructor(InvariantTemplateAsset asset_, InvariantTemplateVault vault_, address[3] memory actors_, uint256 seedAssets) {
        asset = asset_;
        vault = vault_;
        actors = actors_;
        for (uint256 i; i < actors_.length; ++i) {
            vm.prank(actors_[i]);
            asset_.approve(address(vault_), type(uint256).max);
        }
        // Opening custody contributes to ghost flows. Only generated actions increment the counters.
        _deposit(actors_[0], seedAssets);
    }

    function deposit(uint256 actorSeed, uint256 rawAmount) external {
        ++depositAttempts;
        (address actor, uint256 available) = _selectEligibleActor(actorSeed, false);
        if (available == 0) {
            ++skippedDeposits;
            return;
        }

        _deposit(actor, bound(rawAmount, 1, available));
        ++depositCount;
    }

    function _deposit(address actor, uint256 amount) private {
        Balances memory before_ = _read(actor);

        vm.expectEmit(true, false, false, true, address(vault));
        emit Deposited(actor, amount);
        vm.prank(actor);
        vault.deposit(amount);

        Balances memory after_ = _read(actor);
        uint256 receipt = after_.vaultAssets - before_.vaultAssets;
        assertEq(receipt, amount, "vault receipt");
        assertEq(after_.accountAssets, before_.accountAssets - receipt, "actor debit");
        assertEq(after_.accountClaim, before_.accountClaim + receipt, "actor claim delta");
        assertEq(after_.totalClaims, before_.totalClaims + receipt, "total claims delta");
        ghostDeposited += receipt;
    }

    function withdraw(uint256 actorSeed, uint256 rawAmount) external {
        ++withdrawAttempts;
        (address actor, uint256 available) = _selectEligibleActor(actorSeed, true);
        if (available == 0) {
            ++skippedWithdrawals;
            return;
        }

        uint256 amount = bound(rawAmount, 1, available);
        Balances memory before_ = _read(actor);

        vm.expectEmit(true, false, false, true, address(vault));
        emit Withdrawn(actor, amount);
        vm.prank(actor);
        vault.withdraw(amount);

        Balances memory after_ = _read(actor);
        uint256 payout = after_.accountAssets - before_.accountAssets;
        assertEq(payout, amount, "actor receipt");
        assertEq(after_.vaultAssets, before_.vaultAssets - payout, "vault debit");
        assertEq(after_.accountClaim, before_.accountClaim - payout, "actor claim delta");
        assertEq(after_.totalClaims, before_.totalClaims - payout, "total claims delta");
        ghostWithdrawn += payout;
        ++withdrawCount;
    }

    function _selectEligibleActor(uint256 seed, bool withdrawing) internal view returns (address, uint256) {
        uint256 start = seed % actors.length;
        for (uint256 i; i < actors.length; ++i) {
            address actor = actors[(start + i) % actors.length];
            uint256 available = withdrawing ? vault.claimOf(actor) : asset.balanceOf(actor);
            if (available != 0) return (actor, available);
        }
        return (address(0), 0);
    }

    function _read(address actor) internal view returns (Balances memory) {
        return Balances({
            accountAssets: asset.balanceOf(actor),
            vaultAssets: asset.balanceOf(address(vault)),
            accountClaim: vault.claimOf(actor),
            totalClaims: vault.totalClaims()
        });
    }
}

/// @notice Copy to test/invariant/Vault.invariant.t.sol and enable invariant.fail_on_revert.
contract VaultInvariantTemplateTest is Test {
    InvariantTemplateAsset internal asset;
    InvariantTemplateVault internal vault;
    VaultTemplateHandler internal handler;
    address[3] internal actors;
    uint256 internal initialSupply;

    function setUp() public {
        actors = [makeAddr("alice"), makeAddr("bob"), makeAddr("carol")];
        asset = new InvariantTemplateAsset(actors, 100 ether);
        initialSupply = asset.totalSupply();
        vault = new InvariantTemplateVault(asset);
        handler = new VaultTemplateHandler(asset, vault, actors, 1 ether);

        bytes4[] memory selectors = new bytes4[](2);
        selectors[0] = handler.deposit.selector;
        selectors[1] = handler.withdraw.selector;
        targetContract(address(handler));
        targetSelector(FuzzSelector({addr: address(handler), selectors: selectors}));
    }

    function test_Handler_WhenSeeded_ExecutesBothDirections() public {
        assertEq(handler.ghostDeposited(), 1 ether, "opening receipt");
        assertEq(handler.depositAttempts(), 0, "setup excluded");
        assertEq(handler.withdrawAttempts(), 0, "setup excluded");
        _assertAccounting();
        handler.deposit(1, 2 ether);
        handler.withdraw(1, 1 ether);
        assertEq(handler.depositCount(), 1, "deposit executed");
        assertEq(handler.withdrawCount(), 1, "withdraw executed");
        _assertAccounting();
        afterInvariant();
        assertEq(handler.depositAttempts(), 1, "exit excluded");
        assertEq(handler.withdrawAttempts(), 1, "exit excluded");
    }

    /// forge-config: default.invariant.fail-on-revert = true
    function invariant_VaultIsSolventAndAssetsAreConserved() public view {
        _assertAccounting();
    }

    // This fixture promises immediate, fee-free redemption. Keep exits out of handler metrics.
    function afterInvariant() public {
        for (uint256 i; i < actors.length; ++i) {
            address actor = actors[i];
            uint256 claim = vault.claimOf(actor);
            if (claim == 0) continue;
            uint256 before_ = asset.balanceOf(actor);
            vm.expectEmit(true, false, false, true, address(vault));
            emit InvariantTemplateVault.Withdrawn(actor, claim);
            vm.prank(actor);
            vault.withdraw(claim);
            assertEq(asset.balanceOf(actor), before_ + claim, "full payout");
            assertEq(vault.claimOf(actor), 0, "claim cleared");
        }
        assertEq(vault.totalClaims(), 0, "all positions closed");
        assertEq(asset.balanceOf(address(vault)), 0, "no assets stranded");
    }

    function _assertAccounting() internal view {
        uint256 vaultAssets = asset.balanceOf(address(vault));
        uint256 sumClaims;
        uint256 liquidAssets;
        for (uint256 i; i < actors.length; ++i) {
            liquidAssets += asset.balanceOf(actors[i]);
            sumClaims += vault.claimOf(actors[i]);
        }

        assertEq(handler.depositAttempts(), handler.depositCount() + handler.skippedDeposits(), "deposit attempts");
        assertEq(handler.withdrawAttempts(), handler.withdrawCount() + handler.skippedWithdrawals(), "withdraw attempts");
        uint256 deposits = handler.ghostDeposited();
        uint256 withdrawals = handler.ghostWithdrawn();
        assertGe(deposits, withdrawals, "ghost withdrawals within deposits");
        assertEq(sumClaims, deposits - withdrawals, "claims match observed net inflows");
        assertEq(vault.totalClaims(), sumClaims, "aggregate liability");
        assertGe(vaultAssets, sumClaims, "solvency");
        assertEq(vaultAssets, sumClaims, "exact-transfer fixture accounting");
        assertEq(liquidAssets + vaultAssets, initialSupply, "all asset holders are accounted for");
        assertEq(asset.totalSupply(), initialSupply, "fixed supply");
    }
}
