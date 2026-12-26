```solidity
// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Credits} from "./Credits.sol";
import {Test} from "forge-std/Test.sol";

contract CreditsTest is Test {
    Credits private credits;
    address private constant USER = address(0xA11CE);

    function setUp() public {
        credits = new Credits();

        vm.prank(USER);
        credits.earn(7);

        assertEq(credits.credit(USER), 7);
        assertEq(credits.outstanding(), 7);
    }

    function testSpendThreeEmitsSpentAndReducesBalances() public {
        vm.expectEmit(true, false, false, true, address(credits));
        emit Credits.Spent(USER, 3);

        vm.prank(USER);
        credits.spend(3);

        assertEq(credits.credit(USER), 4);
        assertEq(credits.outstanding(), 4);
    }

    function testSpendNineRevertsWithRequestedAndAvailableAmounts() public {
        vm.expectRevert(abi.encodeWithSelector(Credits.TooMuch.selector, 9, 7));

        vm.prank(USER);
        credits.spend(9);

        assertEq(credits.credit(USER), 7);
        assertEq(credits.outstanding(), 7);
    }
}
```
