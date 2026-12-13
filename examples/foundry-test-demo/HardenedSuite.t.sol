// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {SimpleSavings} from "./SimpleSavings.sol";

abstract contract SavingsChecks is Test {
    event Deposited(address indexed account, uint256 amount);
    event Withdrawn(address indexed account, uint256 amount);

    struct Snapshot {
        uint256 accountAssets;
        uint256 vaultAssets;
        uint256 accountSavings;
        uint256 totalSavings;
    }

    SimpleSavings internal vault;

    function _snapshot(address account) internal view returns (Snapshot memory) {
        return Snapshot(account.balance, address(vault).balance, vault.savings(account), vault.totalSavings());
    }

    function _deposit(address account, uint256 amount) internal returns (uint256 received) {
        Snapshot memory before_ = _snapshot(account);
        vm.expectEmit(true, false, false, true, address(vault));
        emit Deposited(account, amount);
        vm.prank(account);
        vault.deposit{value: amount}();

        Snapshot memory after_ = _snapshot(account);
        received = after_.vaultAssets - before_.vaultAssets;
        assertEq(received, amount, "vault receipt");
        assertEq(after_.accountAssets, before_.accountAssets - received, "depositor debit");
        assertEq(after_.accountSavings, before_.accountSavings + received, "depositor claim delta");
        assertEq(after_.totalSavings, before_.totalSavings + received, "total claim delta");
    }

    function _withdraw(address account, uint256 amount) internal returns (uint256 payout) {
        Snapshot memory before_ = _snapshot(account);
        vm.expectEmit(true, false, false, true, address(vault));
        emit Withdrawn(account, amount);
        vm.prank(account);
        vault.withdraw(amount);

        Snapshot memory after_ = _snapshot(account);
        payout = after_.accountAssets - before_.accountAssets;
        assertEq(payout, amount, "withdrawer receipt");
        assertEq(after_.vaultAssets, before_.vaultAssets - payout, "vault debit");
        assertEq(after_.accountSavings, before_.accountSavings - payout, "withdrawer claim delta");
        assertEq(after_.totalSavings, before_.totalSavings - payout, "total claim delta");
    }

    function _assertUnchanged(address account, Snapshot memory before_) internal view {
        Snapshot memory after_ = _snapshot(account);
        assertEq(after_.accountAssets, before_.accountAssets, "account balance unchanged");
        assertEq(after_.vaultAssets, before_.vaultAssets, "vault balance unchanged");
        assertEq(after_.accountSavings, before_.accountSavings, "account claim unchanged");
        assertEq(after_.totalSavings, before_.totalSavings, "total claims unchanged");
    }
}

contract HardenedSuite is SavingsChecks {
    address internal alice;
    address internal bob;
    uint256 internal limit;

    function setUp() public {
        vault = new SimpleSavings();
        alice = makeAddr("alice");
        bob = makeAddr("bob");
        deal(alice, 10 ether);
        deal(bob, 10 ether);
        limit = vault.MAX_WITHDRAWAL();
    }

    function test_Deposit_WhenAmountIsOneWei_EmitsAndCreditsReceipt() public {
        _deposit(alice, 1);
        assertEq(vault.savings(bob), 0, "other saver untouched");
    }

    function test_Deposit_WhenAmountIsZero_RevertsAndPreservesBalances() public {
        Snapshot memory before_ = _snapshot(alice);
        vm.expectRevert(SimpleSavings.ZeroAmount.selector, address(vault));
        vm.prank(alice);
        vault.deposit();
        _assertUnchanged(alice, before_);
    }

    function test_Withdraw_WhenAmountEqualsCap_EmitsAndPaysExactAmount() public {
        _deposit(alice, limit + 1);
        _withdraw(alice, limit);
        assertEq(vault.savings(alice), 1);
    }

    function test_Withdraw_WhenAmountIsZero_RevertsAndPreservesBalances() public {
        _deposit(alice, 1 ether);
        Snapshot memory before_ = _snapshot(alice);
        vm.expectRevert(SimpleSavings.ZeroAmount.selector, address(vault));
        vm.prank(alice);
        vault.withdraw(0);
        _assertUnchanged(alice, before_);
    }

    function test_Withdraw_WhenAmountExceedsCap_RevertsWithExactArguments() public {
        uint256 requested = limit + 1;
        _deposit(alice, requested);
        Snapshot memory before_ = _snapshot(alice);
        vm.expectRevert(
            abi.encodeWithSelector(SimpleSavings.WithdrawalLimit.selector, requested, limit), address(vault)
        );
        vm.prank(alice);
        vault.withdraw(requested);
        _assertUnchanged(alice, before_);
    }

    function test_Withdraw_WhenAnotherSaverHasFunds_RevertsWithOwnBalance() public {
        _deposit(alice, 1 ether);
        Snapshot memory before_ = _snapshot(bob);
        vm.expectRevert(
            abi.encodeWithSelector(SimpleSavings.InsufficientSavings.selector, uint256(1), uint256(0)), address(vault)
        );
        vm.prank(bob);
        vault.withdraw(1);
        _assertUnchanged(bob, before_);
        assertEq(vault.savings(alice), 1 ether, "funded saver untouched");
    }

    function testFuzz_DepositAndWithdrawConserveAssets(uint256 actorSeed, uint256 depositSeed, uint256 withdrawSeed)
        public
    {
        address actor = actorSeed % 2 == 0 ? alice : bob;
        uint256 deposited = bound(depositSeed, 1, actor.balance);
        uint256 maxAmount = deposited < limit ? deposited : limit;
        uint256 withdrawn = bound(withdrawSeed, 1, maxAmount);
        uint256 combinedBefore = actor.balance + address(vault).balance;

        _deposit(actor, deposited);
        _withdraw(actor, withdrawn);

        assertEq(vault.savings(actor), deposited - withdrawn);
        assertEq(actor.balance + address(vault).balance, combinedBefore);
    }
}

contract SavingsHandler is SavingsChecks {
    address[2] private actors;
    uint256 public ghostDeposited;
    uint256 public ghostWithdrawn;
    uint256 public depositAttempts;
    uint256 public withdrawAttempts;
    uint256 public depositCount;
    uint256 public withdrawCount;
    uint256 public skippedDeposits;
    uint256 public skippedWithdrawals;

    constructor(SimpleSavings vault_, address[2] memory actors_) {
        vault = vault_;
        actors = actors_;
    }

    function deposit(uint256 seed, uint256 amountSeed) external {
        ++depositAttempts;
        address actor = _actor(seed, false);
        if (actor == address(0)) {
            ++skippedDeposits;
            return;
        }
        ghostDeposited += _deposit(actor, bound(amountSeed, 1, actor.balance));
        ++depositCount;
    }

    function withdraw(uint256 seed, uint256 amountSeed) external {
        ++withdrawAttempts;
        address actor = _actor(seed, true);
        if (actor == address(0)) {
            ++skippedWithdrawals;
            return;
        }
        uint256 saved = vault.savings(actor);
        uint256 limit = vault.MAX_WITHDRAWAL();
        ghostWithdrawn += _withdraw(actor, bound(amountSeed, 1, saved < limit ? saved : limit));
        ++withdrawCount;
    }

    function _actor(uint256 seed, bool withdrawing) private view returns (address) {
        uint256 start = seed % actors.length;
        for (uint256 i; i < actors.length; ++i) {
            address actor = actors[(start + i) % actors.length];
            uint256 available = withdrawing ? vault.savings(actor) : actor.balance;
            if (available != 0) return actor;
        }
        return address(0);
    }
}

contract SavingsInvariantSuite is SavingsChecks {
    SavingsHandler internal handler;
    address[2] internal actors;
    uint256 internal initialFunds;

    function setUp() public {
        vault = new SimpleSavings();
        actors = [makeAddr("alice"), makeAddr("bob")];
        deal(actors[0], 10 ether);
        deal(actors[1], 10 ether);
        initialFunds = actors[0].balance + actors[1].balance;
        handler = new SavingsHandler(vault, actors);
        handler.deposit(0, 1 ether);

        bytes4[] memory selectors = new bytes4[](2);
        selectors[0] = handler.deposit.selector;
        selectors[1] = handler.withdraw.selector;
        targetContract(address(handler));
        targetSelector(FuzzSelector({addr: address(handler), selectors: selectors}));
    }

    function test_Handler_WhenSeeded_ExecutesDepositAndWithdrawal() public {
        handler.deposit(1, 2 ether);
        handler.withdraw(1, 1 ether);
        assertEq(handler.depositCount(), 2);
        assertEq(handler.withdrawCount(), 1);
        _assertAccounting();
    }

    function test_Handler_WhenNoActorIsEligible_CountsSkips() public {
        handler.withdraw(0, 1 ether);
        handler.withdraw(0, 1);
        assertEq(handler.skippedWithdrawals(), 1);
        assertEq(handler.ghostWithdrawn(), 1 ether);
        handler.deposit(0, actors[0].balance);
        handler.deposit(1, actors[1].balance);
        handler.deposit(0, 1);
        assertEq(handler.skippedDeposits(), 1);
        assertEq(handler.ghostDeposited(), initialFunds + 1 ether);
        _assertAccounting();
        _assertExit();
    }

    function _assertExit() private {
        // Exit through the vault directly so generated action counts stay unchanged.
        uint256 limit = vault.MAX_WITHDRAWAL();
        assertGt(limit, 0, "positive withdrawal cap");
        for (uint256 i; i < actors.length; ++i) {
            address actor = actors[i];
            uint256 remaining = vault.savings(actor);
            while (remaining != 0) {
                uint256 amount = remaining < limit ? remaining : limit;
                _withdraw(actor, amount);
                remaining -= amount;
            }
            assertEq(vault.savings(actor), 0, "claim cleared");
        }
        assertEq(vault.totalSavings(), 0, "all positions closed");
        assertEq(address(vault).balance, 0, "no assets stranded");
    }

    function afterInvariant() public {
        _assertExit();
        // The demo runner collects one record per campaign run in its temporary workspace.
        if (!vm.envOr("SAVINGS_REPORT_METRICS", false)) return;
        string memory key = "handler";
        // Exclude the single successful setup deposit from campaign traffic.
        vm.serializeUint(key, "depositAttempts", handler.depositAttempts() - 1);
        vm.serializeUint(key, "depositSuccesses", handler.depositCount() - 1);
        vm.serializeUint(key, "depositSkips", handler.skippedDeposits());
        vm.serializeUint(key, "withdrawAttempts", handler.withdrawAttempts());
        vm.serializeUint(key, "withdrawSuccesses", handler.withdrawCount());
        string memory record = vm.serializeUint(key, "withdrawSkips", handler.skippedWithdrawals());
        vm.writeLine("handler-metrics.jsonl", record);
    }

    /// forge-config: default.invariant.fail-on-revert = true
    function invariant_SavingsAreSolventAndConserved() public view {
        _assertAccounting();
    }

    function _assertAccounting() private view {
        uint256 custody = address(vault).balance;
        uint256 claims = vault.savings(actors[0]) + vault.savings(actors[1]);
        assertEq(handler.depositAttempts(), handler.depositCount() + handler.skippedDeposits(), "deposit attempts");
        assertEq(handler.withdrawAttempts(), handler.withdrawCount() + handler.skippedWithdrawals(), "withdraw attempts");
        uint256 deposits = handler.ghostDeposited();
        uint256 withdrawals = handler.ghostWithdrawn();
        assertGe(deposits, withdrawals, "ghost payouts within receipts");
        assertEq(vault.totalSavings(), claims, "aggregate claims");
        assertEq(claims, deposits - withdrawals, "claims match observed flow");
        assertGe(custody, claims, "solvency");
        assertEq(custody + actors[0].balance + actors[1].balance, initialFunds, "fixture conservation");
    }
}
