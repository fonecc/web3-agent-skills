```solidity
// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Credits} from "./Credits.sol";
import {Test} from "forge-std/Test.sol";

contract CreditsHandler is Test {
    Credits public immutable credits;
    address[2] public actors;
    mapping(address => uint256) public earned;
    mapping(address => uint256) public spent;

    constructor(Credits credits_) {
        credits = credits_;
        actors[0] = makeAddr("alice");
        actors[1] = makeAddr("bob");
    }

    function earn(uint256 actorSeed, uint256 amountSeed) external {
        address actor = actors[actorSeed % 2];
        uint256 amount = bound(amountSeed, 1, type(uint128).max);

        vm.prank(actor);
        credits.earn(amount);
        earned[actor] += amount;
    }

    function spend(uint256 actorSeed, uint256 amountSeed) external {
        address actor = actors[actorSeed % 2];
        uint256 available = earned[actor] - spent[actor];
        if (available == 0) return;

        uint256 amount = bound(amountSeed, 1, available);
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

        // Fund both actors through the handler so either can spend on the first call.
        handler.earn(0, 100);
        handler.earn(1, 100);

        bytes4[] memory selectors = new bytes4[](2);
        selectors[0] = CreditsHandler.earn.selector;
        selectors[1] = CreditsHandler.spend.selector;
        targetSelector(FuzzSelector({addr: address(handler), selectors: selectors}));
        targetContract(address(handler));
    }

    function invariant_balancesAndOutstandingMatchNetFlows() public view {
        uint256 totalBalances;
        uint256 totalNetFlows;

        for (uint256 i = 0; i < 2; i++) {
            address actor = handler.actors(i);
            uint256 balance = credits.credit(actor);
            uint256 netFlow = handler.earned(actor) - handler.spent(actor);

            assertEq(balance, netFlow, "Actor balance differs from net flow");
            totalBalances += balance;
            totalNetFlows += netFlow;
        }

        assertEq(credits.outstanding(), totalBalances, "Outstanding differs from balances");
        assertEq(credits.outstanding(), totalNetFlows, "Outstanding differs from net flows");
    }
}
```
