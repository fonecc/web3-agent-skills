// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";

/// @dev Local exact-transfer fixture. It implements only the token operations used by this suite.
contract UnitTemplateAsset {
    mapping(address account => uint256 balance) public balanceOf;
    mapping(address owner => mapping(address spender => uint256 amount)) public allowance;
    uint256 public immutable totalSupply;

    constructor(address[2] memory holders, uint256 funding) {
        balanceOf[holders[0]] = funding;
        balanceOf[holders[1]] = funding;
        totalSupply = funding * 2;
    }

    function approve(address spender, uint256 amount) external {
        allowance[msg.sender][spender] = amount;
    }

    function transferFrom(address owner, address recipient, uint256 amount) external {
        allowance[owner][msg.sender] -= amount;
        balanceOf[owner] -= amount;
        balanceOf[recipient] += amount;
    }
}

/// @dev Replace this sample subject with the project contract when adapting the tests.
contract UnitTemplateVault {
    error AmountOutOfRange(uint256 amount, uint256 minimum, uint256 maximum);

    event Deposited(address indexed account, uint256 assets);

    uint256 public constant MIN_DEPOSIT = 1;
    uint256 public constant MAX_DEPOSIT = 100 ether;
    UnitTemplateAsset public immutable asset;
    mapping(address account => uint256 amount) public claimOf;
    uint256 public totalClaims;

    constructor(UnitTemplateAsset asset_) {
        asset = asset_;
    }

    function deposit(uint256 amount) external {
        if (amount < MIN_DEPOSIT || amount > MAX_DEPOSIT) {
            revert AmountOutOfRange(amount, MIN_DEPOSIT, MAX_DEPOSIT);
        }
        asset.transferFrom(msg.sender, address(this), amount);
        claimOf[msg.sender] += amount;
        totalClaims += amount;
        emit Deposited(msg.sender, amount);
    }
}

/// @notice Copy to test/unit/VaultDeposit.t.sol and preserve the project's forge-std remapping.
contract VaultDepositTemplateTest is Test {
    event Deposited(address indexed account, uint256 assets);

    struct Balances {
        uint256 accountAssets;
        uint256 vaultAssets;
        uint256 accountClaim;
        uint256 totalClaims;
        uint256 supply;
    }

    UnitTemplateAsset internal asset;
    UnitTemplateVault internal vault;
    address[2] internal actors;
    uint256 internal minimum;
    uint256 internal maximum;

    function setUp() public {
        actors = [makeAddr("alice"), makeAddr("bob")];
        asset = new UnitTemplateAsset(actors, 100 ether);
        vault = new UnitTemplateVault(asset);
        minimum = vault.MIN_DEPOSIT();
        maximum = vault.MAX_DEPOSIT();

        for (uint256 i; i < actors.length; ++i) {
            vm.prank(actors[i]);
            asset.approve(address(vault), maximum);
        }
    }

    function test_Deposit_WhenAmountIsOne_CreditsExactReceipt() public {
        _assertDeposit(actors[0], 1);
    }

    function test_Deposit_WhenAmountIsMaximum_CreditsExactReceipt() public {
        _assertDeposit(actors[0], maximum);
    }

    function test_Deposit_WhenAmountIsZero_RevertsWithBounds() public {
        _assertRejectedDeposit(actors[0], 0);
    }

    function test_Deposit_WhenAmountExceedsMaximum_RevertsWithBounds() public {
        _assertRejectedDeposit(actors[1], maximum + 1);
    }

    function testFuzz_DepositConservesAssetsAndCreditsTheCaller(uint256 actorSeed, uint256 rawAmount) public {
        address account = actors[actorSeed % actors.length];
        uint256 amount = bound(rawAmount, minimum, maximum);
        _assertDeposit(account, amount);
    }

    function _assertDeposit(address account, uint256 amount) internal {
        Balances memory before_ = _read(account);

        vm.expectEmit(true, false, false, true, address(vault));
        emit Deposited(account, amount);
        vm.prank(account);
        vault.deposit(amount);

        Balances memory after_ = _read(account);
        assertEq(after_.accountClaim, before_.accountClaim + amount, "caller claim delta");
        assertEq(after_.totalClaims, before_.totalClaims + amount, "total claims delta");
        assertEq(after_.accountAssets, before_.accountAssets - amount, "caller debit");
        assertEq(after_.vaultAssets, before_.vaultAssets + amount, "vault receipt");
        assertEq(
            after_.accountAssets + after_.vaultAssets, before_.accountAssets + before_.vaultAssets, "asset conservation"
        );
        assertEq(after_.supply, before_.supply, "supply unchanged");
    }

    function _assertRejectedDeposit(address account, uint256 amount) internal {
        Balances memory before_ = _read(account);
        vm.expectRevert(
            abi.encodeWithSelector(UnitTemplateVault.AmountOutOfRange.selector, amount, minimum, maximum),
            address(vault)
        );
        vm.prank(account);
        vault.deposit(amount);

        Balances memory after_ = _read(account);
        assertEq(after_.accountClaim, before_.accountClaim, "caller claim unchanged");
        assertEq(after_.totalClaims, before_.totalClaims, "total claims unchanged");
        assertEq(after_.accountAssets, before_.accountAssets, "caller balance unchanged");
        assertEq(after_.vaultAssets, before_.vaultAssets, "vault balance unchanged");
        assertEq(after_.supply, before_.supply, "supply unchanged");
    }

    function _read(address account) internal view returns (Balances memory) {
        return Balances({
            accountAssets: asset.balanceOf(account),
            vaultAssets: asset.balanceOf(address(vault)),
            accountClaim: vault.claimOf(account),
            totalClaims: vault.totalClaims(),
            supply: asset.totalSupply()
        });
    }
}
