```solidity
// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Credits} from "./Credits.sol";
import {Test} from "forge-std/Test.sol";

contract CreditsHandler is Test {
    Credits internal immutable credits;
    address[2] internal actors;

    mapping(address => uint256) public earned;
    mapping(address => uint256) public spent;

    constructor(Credits credits_, address alice, address bob) {
        credits = credits_;
        actors[0] = alice;
        actors[1] = bob;
    }

    function earn(uint256 actorSeed, uint256 amountSeed) external {
        address actor = actors[actorSeed % 2];
        uint256 amount = bound(amountSeed, 1, type(uint128).max);

        vm.prank(actor);
        credits.earn(amount);
        earned[actor] += amount;
    }

    function spend(uint256 actorSeed, uint256 amountSeed) external {
        uint256 index = actorSeed % 2;
        address actor = actors[index];
        uint256 available = earned[actor] - spent[actor];

        if (available == 0) {
            actor = actors[1 - index];
            available = earned[actor] - spent[actor];
            if (available == 0) return;
        }

        uint256 amount = bound(amountSeed, 1, available);

        vm.prank(actor);
        credits.spend(amount);
        spent[actor] += amount;
    }
}

contract CreditsInvariantTest is Test {
    Credits internal credits;
    CreditsHandler internal handler;
    address internal alice;
    address internal bob;

    function setUp() public {
        alice = makeAddr("alice");
        bob = makeAddr("bob");
        credits = new Credits();
        handler = new CreditsHandler(credits, alice, bob);

        bytes4[] memory selectors = new bytes4[](2);
        selectors[0] = CreditsHandler.earn.selector;
        selectors[1] = CreditsHandler.spend.selector;
        targetSelector(FuzzSelector({addr: address(handler), selectors: selectors}));
        targetContract(address(handler));
    }

    function test_bothActionsSucceedForBothActors() public {
        handler.earn(0, 10);
        handler.earn(1, 20);
        handler.spend(0, 3);
        handler.spend(1, 8);

        assertEq(credits.credit(alice), 7);
        assertEq(credits.credit(bob), 12);
        assertEq(credits.outstanding(), 19);
        invariant_balancesAndOutstandingMatchNetFlows();
    }

    function invariant_balancesAndOutstandingMatchNetFlows() public view {
        uint256 aliceNet = handler.earned(alice) - handler.spent(alice);
        uint256 bobNet = handler.earned(bob) - handler.spent(bob);
        uint256 aliceBalance = credits.credit(alice);
        uint256 bobBalance = credits.credit(bob);

        assertEq(aliceBalance, aliceNet);
        assertEq(bobBalance, bobNet);
        assertEq(credits.outstanding(), aliceBalance + bobBalance);
        assertEq(credits.outstanding(), aliceNet + bobNet);
    }
}
```
