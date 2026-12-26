```solidity
// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Credits} from "./Credits.sol";
import {Test} from "forge-std/Test.sol";

contract CreditsHandler is Test {
    Credits private immutable credits;
    address[2] public actors;

    mapping(address => uint256) public earned;
    mapping(address => uint256) public spent;

    constructor(Credits credits_) {
        credits = credits_;
        actors[0] = makeAddr("alice");
        actors[1] = makeAddr("bob");
    }

    function earn(uint256 actorSeed, uint256 amount) external {
        address actor = actors[actorSeed % 2];
        amount = bound(amount, 1, type(uint128).max);

        vm.prank(actor);
        credits.earn(amount);
        earned[actor] += amount;
    }

    function spend(uint256 actorSeed, uint256 amount) external {
        address actor = actors[actorSeed % 2];
        uint256 available = earned[actor] - spent[actor];
        if (available == 0) return;

        amount = bound(amount, 1, available);
        vm.prank(actor);
        credits.spend(amount);
        spent[actor] += amount;
    }
}

contract CreditsInvariantTest is Test {
    Credits private credits;
    CreditsHandler private handler;

    function setUp() public {
        credits = new Credits();
        handler = new CreditsHandler(credits);

        // Give both actors spendable credit and verify both actions succeed.
        for (uint256 i = 0; i < 2; i++) {
            handler.earn(i, 2);
            handler.spend(i, 1);
            assertEq(credits.credit(handler.actors(i)), 1);
        }
        assertEq(credits.outstanding(), 2);

        bytes4[] memory selectors = new bytes4[](2);
        selectors[0] = CreditsHandler.earn.selector;
        selectors[1] = CreditsHandler.spend.selector;
        targetSelector(FuzzSelector({addr: address(handler), selectors: selectors}));
        targetContract(address(handler));
    }

    function invariant_outstandingMatchesBalancesAndNetFlows() public view {
        uint256 totalBalances;
        uint256 totalNetFlows;

        for (uint256 i = 0; i < 2; i++) {
            address actor = handler.actors(i);
            uint256 balance = credits.credit(actor);
            uint256 netFlow = handler.earned(actor) - handler.spent(actor);

            assertEq(balance, netFlow);
            totalBalances += balance;
            totalNetFlows += netFlow;
        }

        assertEq(credits.outstanding(), totalBalances);
        assertEq(credits.outstanding(), totalNetFlows);
    }
}
```
