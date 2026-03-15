// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {SimpleSavings} from "./SimpleSavings.sol";

/// @notice Intentionally incomplete tests for comparison with HardenedSuite.
contract WeakBaseline is Test {
    SimpleSavings internal vault;

    function setUp() public {
        vault = new SimpleSavings();
    }

    function testDeposit() public {
        address saver = makeAddr("saver");
        deal(saver, 1 ether);
        vm.prank(saver);
        vault.deposit{value: 1 ether}();
        assertEq(vault.savings(saver), 1 ether);
    }

    function testWithdrawReverts() public {
        vm.expectRevert();
        vault.withdraw(1 ether);
    }
}
