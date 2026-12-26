```solidity
// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Credits} from "./Credits.sol";
import {Test} from "forge-std/Test.sol";

contract CreditsTest is Test {
    Credits private credits;

    function setUp() public {
        credits = new Credits();
        credits.earn(7);
    }

    function test_SpendThreeAfterEarningSeven() public {
        vm.expectEmit(true, false, false, true, address(credits));
        emit Credits.Spent(address(this), 3);

        credits.spend(3);

        assertEq(credits.credit(address(this)), 4);
        assertEq(credits.outstanding(), 4);
    }

    function test_SpendNineRevertsWithSevenAvailable() public {
        vm.expectRevert(
            abi.encodeWithSelector(Credits.TooMuch.selector, uint256(9), uint256(7))
        );

        credits.spend(9);

        assertEq(credits.credit(address(this)), 7);
        assertEq(credits.outstanding(), 7);
    }
}
```
