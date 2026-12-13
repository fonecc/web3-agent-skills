// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {MiniVaultSwap, IMiniVaultOracle} from "../MiniVaultSwap.sol";

contract FixtureToken is ERC20 {
    bool private immutable deductFee;

    constructor(bool fee) ERC20("Local fixture", "FIX") {
        deductFee = fee;
        _mint(msg.sender, 100);
    }

    function _update(address from, address to, uint256 amount) internal override {
        if (deductFee && from != address(0) && to != address(0) && amount > 1) {
            super._update(from, address(0), 1);
            amount -= 1;
        }
        super._update(from, to, amount);
    }
}

contract LocalQuote is IMiniVaultOracle {
    uint256 public observed = block.timestamp;
    uint256 public rate = 2e18;

    function setObserved(uint256 timestamp) external {
        observed = timestamp;
    }

    function setRate(uint256 value) external {
        rate = value;
    }

    function rateAndTimestamp() external view returns (uint256, uint256) {
        return (rate, observed);
    }
}

contract MiniVaultSwapChecks {
    FixtureToken private input;
    FixtureToken private output;
    LocalQuote private oracle;
    MiniVaultSwap private vault;

    function setUp() public {
        input = new FixtureToken(false);
        output = new FixtureToken(false);
        oracle = new LocalQuote();
        vault = new MiniVaultSwap(input, output, oracle, 60);
        input.approve(address(vault), 10);
        output.transfer(address(vault), 100);
    }

    function test_PermitUnavailable_UsesExistingAllowance() public {
        vault.depositWithPermit(4, block.timestamp, 0, bytes32(0), bytes32(0));
        require(vault.credit(address(this)) == 4 && input.balanceOf(address(vault)) == 4, "receipt");
        require(input.allowance(address(this), address(vault)) == 6, "allowance");
    }

    function test_SequentialDeposits_ReleaseTransientGuard() public {
        vault.deposit(2);
        vault.deposit(3);
        require(vault.credit(address(this)) == 5 && input.balanceOf(address(vault)) == 5, "batch");
    }

    function test_ShortReceipt_RollsBackCreditAndTransfer() public {
        FixtureToken feeToken = new FixtureToken(true);
        MiniVaultSwap feeVault = new MiniVaultSwap(feeToken, output, oracle, 60);
        feeToken.approve(address(feeVault), 5);
        try feeVault.deposit(5) {
            revert("expected short receipt rejection");
        } catch (bytes memory reason) {
            require(keccak256(reason) == keccak256(abi.encodeWithSelector(MiniVaultSwap.InexactTransfer.selector, 5)), "error");
        }
        require(feeVault.credit(address(this)) == 0 && feeToken.balanceOf(address(feeVault)) == 0, "custody");
        require(feeToken.balanceOf(address(this)) == 100, "payer");
    }

    function test_Withdraw_ShortPayoutRollsBackThenExactPayoutSucceeds() public {
        FixtureToken feeInput = new FixtureToken(true);
        MiniVaultSwap feeVault = new MiniVaultSwap(feeInput, output, oracle, 60);
        feeInput.approve(address(feeVault), 2);
        feeVault.deposit(1);
        feeVault.deposit(1);
        try feeVault.withdraw(2) {
            revert("expected short withdrawal rejection");
        } catch (bytes memory reason) {
            require(keccak256(reason) == keccak256(abi.encodeWithSelector(MiniVaultSwap.InexactTransfer.selector, 2)), "payout error");
        }
        require(feeVault.credit(address(this)) == 2 && feeInput.balanceOf(address(feeVault)) == 2, "withdraw rollback");
        require(feeInput.balanceOf(address(this)) == 98, "recipient rollback");
        feeVault.withdraw(1);
        require(feeVault.credit(address(this)) == 1 && feeInput.balanceOf(address(feeVault)) == 1, "withdraw debit");
        require(feeInput.balanceOf(address(this)) == 99, "recipient receipt");
    }

    function test_Swap_ShortOutputRollsBackCreditAndPayout() public {
        FixtureToken feeOutput = new FixtureToken(true);
        MiniVaultSwap feeVault = new MiniVaultSwap(input, feeOutput, oracle, 60);
        feeOutput.transfer(address(feeVault), 5);
        input.approve(address(feeVault), 1);
        feeVault.deposit(1);
        try feeVault.swap(1, 2, block.timestamp) {
            revert("expected short swap payout rejection");
        } catch (bytes memory reason) {
            require(keccak256(reason) == keccak256(abi.encodeWithSelector(MiniVaultSwap.InexactTransfer.selector, 2)), "payout error");
        }
        require(feeVault.credit(address(this)) == 1 && input.balanceOf(address(feeVault)) == 1, "credit rollback");
        require(feeOutput.balanceOf(address(feeVault)) == 4 && feeOutput.balanceOf(address(this)) == 95, "output rollback");
    }

    function test_Swap_DustRollsBackThenFirstWholeUnitSettles() public {
        oracle.setRate(5e17); // Two input base units buy one output base unit.
        vault.deposit(2);
        try vault.swap(1, 1, block.timestamp) {
            revert("expected dust rejection");
        } catch (bytes memory reason) {
            bytes memory expected = abi.encodeWithSelector(MiniVaultSwap.MinimumOutput.selector, 0, 1);
            require(keccak256(reason) == keccak256(expected), "dust error");
        }
        require(vault.credit(address(this)) == 2 && input.balanceOf(address(vault)) == 2, "dust credit");
        require(output.balanceOf(address(vault)) == 100 && output.balanceOf(address(this)) == 0, "dust payout");

        vault.swap(2, 1, block.timestamp);
        require(vault.credit(address(this)) == 0 && input.balanceOf(address(vault)) == 2, "whole unit credit");
        require(output.balanceOf(address(vault)) == 99 && output.balanceOf(address(this)) == 1, "whole unit payout");
    }

    function test_QuoteFreshnessAndMinimumOutput_GateSettlement() public {
        vault.deposit(4);
        oracle.setObserved(block.timestamp - 61);
        try vault.swap(4, 8, block.timestamp) {
            revert("expected stale quote rejection");
        } catch (bytes memory reason) {
            require(keccak256(reason) == keccak256(abi.encodeWithSelector(MiniVaultSwap.InvalidQuote.selector)), "quote error");
        }
        oracle.setObserved(block.timestamp);
        try vault.swap(4, 9, block.timestamp) {
            revert("expected minimum output rejection");
        } catch (bytes memory reason) {
            require(keccak256(reason) == keccak256(abi.encodeWithSelector(MiniVaultSwap.MinimumOutput.selector, 8, 9)), "minimum error");
        }
        require(vault.credit(address(this)) == 4 && output.balanceOf(address(this)) == 0, "rollback");
        vault.swap(4, 8, block.timestamp);
        require(vault.credit(address(this)) == 0 && output.balanceOf(address(this)) == 8, "payout");
    }
}
