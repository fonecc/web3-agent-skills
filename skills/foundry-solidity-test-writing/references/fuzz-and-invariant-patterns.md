# Fuzz and Invariant Patterns

Choose stateless fuzzing for an independent input property and a stateful handler for properties that span multiple transitions. The [test suite template](../assets/test-suite-template.sol) and [handler template](../assets/handler-invariant-template.sol) are complete local examples.

## Stateless fuzzing

### Construct the domain

1. Choose the actor and fixture state before calculating the permitted amounts.
2. State the interval in protocol terms. A deposit maximum can depend on token balance, allowance, a per-user limit, and the remaining cap.
3. Use `bound(raw, min, max)` when the interval is nonempty. The endpoints are included. Resolve an empty interval through deliberate fixture setup or a separate rejection case.
4. Construct related values in sequence. Derive a lower bound first, then construct the partner value from the remaining admissible interval.
5. Reserve `vm.assume` for a narrow explicit exclusion where constructing the input would be less clear. An assumption that rejects most random inputs spends the run budget on discards and can cause `TooManyRejections`.
6. Add dedicated tests for zero, one, the exact cap, the first invalid value, and branch or rounding edges. Use an explicit negative property for the invalid domain instead of discarding it.
7. Record a failing fuzz seed and the minimized input from Forge. Reproduce under the same profile and turn a stable counterexample into a deterministic regression test.

### Rotate actors and control time

- Use a small nonempty set of funded, labeled actors. Select by taking the seed modulo the candidate count or using an equivalent index bound.
- Separate authority and recipient roles when the interface distinguishes them. Test explicit invalid roles with exact error assertions.
- Read the actor, allowance, current state, and expected event arguments before arming `vm.prank`.
- Within a test, derive each timestamp from a known start and a bounded offset. For persistent handler time changes, advance by a bounded nonnegative delta and account for deadlines and maximum safe addition.
- Test just before, exactly at, and after the limit separately when inclusivity is part of the interface.
- When reading back a warped timestamp or block number inside optimized test code, use `vm.getBlockTimestamp()` or `vm.getBlockNumber()` if an opcode read could be optimized as constant within the call.

This timing example makes actor selection and the closed interval explicit. No assets move in this fixture.

```solidity
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";

contract WindowFixture {
    error OutsideWindow(uint256 current, uint256 opensAt, uint256 closesAt);

    event Recorded(address indexed account, uint256 timestamp);

    uint256 public constant OPENS_AT = 1_700_000_000;
    uint256 public constant CLOSES_AT = OPENS_AT + 7 days;
    mapping(address account => uint256 timestamp) public recordedAt;

    function record() external {
        uint256 current = block.timestamp;
        if (current < OPENS_AT || current > CLOSES_AT) {
            revert OutsideWindow(current, OPENS_AT, CLOSES_AT);
        }
        recordedAt[msg.sender] = current;
        emit Recorded(msg.sender, current);
    }
}

contract WindowFuzzExample is Test {
    event Recorded(address indexed account, uint256 timestamp);

    WindowFixture internal window;
    address[2] internal actors;

    function setUp() public {
        window = new WindowFixture();
        actors = [makeAddr("alice"), makeAddr("bob")];
    }

    function testFuzz_RecordWritesTheSelectedActorInsideTheWindow(uint256 rawActor, uint256 rawTime)
        public
    {
        uint256 index = rawActor % actors.length;
        address actor = actors[index];
        address other = actors[1 - index];
        uint256 timestamp = bound(rawTime, window.OPENS_AT(), window.CLOSES_AT());
        vm.warp(timestamp);
        uint256 actorBefore = window.recordedAt(actor);
        uint256 otherBefore = window.recordedAt(other);

        vm.expectEmit(true, false, false, true, address(window));
        emit Recorded(actor, timestamp);
        vm.prank(actor);
        window.record();

        assertEq(actorBefore, 0);
        assertEq(window.recordedAt(actor), timestamp);
        assertEq(window.recordedAt(other), otherBefore);
    }

    function test_Record_WhenOneSecondLate_RevertsWithWindow() public {
        uint256 opensAt = window.OPENS_AT();
        uint256 closesAt = window.CLOSES_AT();
        uint256 timestamp = closesAt + 1;
        vm.warp(timestamp);
        address actor = actors[0];
        uint256 before_ = window.recordedAt(actor);

        vm.expectRevert(
            abi.encodeWithSelector(WindowFixture.OutsideWindow.selector, timestamp, opensAt, closesAt),
            address(window)
        );
        vm.prank(actor);
        window.record();

        assertEq(window.recordedAt(actor), before_);
    }
}
```

## Stateful invariant testing

### Handler architecture

| Component | Responsibility |
| --- | --- |
| System fixture | Deploy subject and dependencies with known state. Stage an initial valid position through the handler or account for its exact starting balances separately. |
| Actor model | Use a finite actor pool with verified funding, allowance, approvals, and role. Select an eligible actor before bounding the amount. |
| Handler actions | Expose a narrow, meaningful public surface for the campaign. Each action prepares inputs, executes once under the chosen actor, and checks its effects. |
| Ghost state | Track independently observed successful flows, actor-level aggregates, and completed action counts. Preserve starting values explicitly. |
| Target selection | Use `targetContract` to focus the campaign, and `targetSelector(FuzzSelector(...))` to restrict it to the intended action selectors. |
| Invariant assertions | Check independent accounting rules throughout generated sequences. Keep related assertions together when they must share a single campaign trajectory. |
| End-of-run checks | Use `afterInvariant()` for aggregate or end-state checks. Verify the exact hook signature and semantics in the pinned Forge release. |

### Keep actions reachable

1. Design valid state-machine edges first. A deposit bounds against current available assets and allowance. A withdrawal bounds against the actor's live claim and applicable liquidity.
2. Iterate over an explicit small actor pool when a seeded index has no balance or claim. If every actor is ineligible, track the intentional no-op as a skip.
3. Seed at least one valid withdrawal path. Prove deposit and withdraw reachability in a deterministic handler test. Track successes and skips and inspect them when validating campaign usefulness.
4. Separate valid-action campaigns from exact-revert unit tests. For a campaign intended to produce admissible calls, use `fail_on_revert = true` and fix unexpected failures at the input generator or subject. The template enables it inline for the default profile. Apply the equivalent setting to any CI profile that runs the campaign.
5. Avoid including helper, fixture administration, view, and unbounded mutation selectors as fuzz targets. Verify the actual selector table from Forge.
6. Treat high calls with low successes as a coverage gap. A handler returning normally after an intentional skip may still appear as a successful external call in the Forge selector table. Use application-level counters for state transitions.
7. Save minimized failure sequences and replay them using the project's version and profile. When a fixed sequence expresses a stable behavior guarantee, add it to the local regression suite.

### Model ghost variables from observations

- Snapshot custody and actor balances before the call. Read them again after success.
- Increment `ghostDeposited` by the verified receipt and `ghostWithdrawn` by the verified payout.
- Assert the corresponding debit, credit, liabilities, and event in the handler where useful.
- Keep initial balances separate or route seeding through the same ghost-updating path.
- For a fee-bearing asset, keep net amounts, gross amounts, and explicit fee sinks separate.
- For systems with mint, burn, donation, yield, or debt operations, model those flows as named terms. Include every actor and asset holder needed for the claimed conservation equation.
- Track a model independently of the contract field it is intended to check.

### Example DeFi properties

| Property | Model and scope |
| --- | --- |
| Solvency | Conservatively realizable assets cover outstanding claims in the same units. For the exact-transfer fixture, sum individual claims and compare them with token custody. |
| Conservation | Starting balances plus authorized external inflows and minting equal ending balances plus known external outflows and burns. Include fee destinations and modeled actor holdings. |
| One-to-one ledger identity | Tracked claims equal opening claims plus observed deposits minus withdrawals, accounting for any extra flows explicitly allowed by the model. |
| Share-price monotonicity | Define a specific non-loss transition and accounting policy, then check assets per share over that transition. State rounding tolerance, handle zero supply, and model fees, losses, or socialization separately. |
| Exit or liveness | Assets covering liabilities still need a working redemption path. Test the promised payout under the documented liquidity, delay and limit rules. |

For comparing two share rates, choose checked full-precision math or cross-products with proven operand bounds. Avoid integer division that erases the difference under test.

### Verify redemption after a sequence

- Keep solvency and conservation in `invariant_*`. For immediate redemption, use [Forge's afterInvariant hook](https://getfoundry.sh/forge/invariant-testing/) to attempt withdrawal of each actor's remaining claim after each successful run. Combine this with any existing hook.
- Snapshot claims before redemption and use the normal withdrawal path. For a positive per-call cap, split each claim into bounded payments. Require progress and check the exact recipient delta, remaining claim and aggregate debt. Test a populated position deterministically so an empty final state cannot be the only evidence.
- Call the subject directly or capture campaign metrics before cleanup. Keep exit calls separate from generated selector counts and ghost flows. Verify final custody against permitted reserves or dust. Zero is appropriate for the closed, fee-free template.
- For queued or conditional redemption, check the promised queue state and test completion under explicit eligibility and liquidity assumptions. Report the sampled states and limits. A successful campaign cannot establish universal liveness.

### Replay a failure

1. Save the smallest failing arguments or ordered calls with senders and values, the assertion and the observed mismatch. Record the revision, Forge and compiler versions, profile, worker count, seed, runs and depth. Record call isolation for transient state or gas comparisons.
2. Recreate the starting state, including actor balances and any pinned fork. Note whether a persisted corpus or previous failures were loaded. Preserve those inputs separately before trying an empty cache in a fresh workspace.
3. Run the minimized example as a deterministic test there. Confirm the same assertion fails for the same reason. A seed alone can produce a different sequence when workers, corpus or tool versions change.

### Check assertion sensitivity

Start from a passing test. In a disposable copy change one observable result, such as an event amount, a custom error argument or a claim delta. Rerun the focused test, verify the exact failing assertion, restore the fixture and confirm it passes. For stateful suites also check a populated exit and require successful generated actions across the campaign. A selector that only skips can still report many calls.

If the installed Forge supports [mutation testing](https://www.getfoundry.sh/guides/mutation-testing), inspect the actual surviving changes. Report invalid, skipped and timed-out cases separately. Command success alone does not establish assertion sensitivity.

## Foundry configuration

The following is a starting point. Pin the version and inspect resolved configuration with `forge config`. Adjust the campaign to the time budget and review relevant metrics.

```toml
[profile.default.fuzz]
runs = 256

[profile.default.invariant]
runs = 128
depth = 64
fail_on_revert = true
show_metrics = true

[profile.ci.fuzz]
runs = 1024

[profile.ci.invariant]
runs = 256
depth = 128
fail_on_revert = true
show_metrics = true
```

`runs` controls the number of independent invariant sequences and `depth` controls their action budget. A fixed seed is useful when reproducing or measuring against a stable baseline. Explore multiple seeds over time to broaden coverage. Diagnose rejection limits and skip-heavy actions before increasing run budgets.

## References

- [Foundry invariant testing](https://www.getfoundry.sh/guides/invariant-testing/) · [Foundry testing configuration](https://www.getfoundry.sh/config/reference/testing)
- [Forge Std bound](https://www.getfoundry.sh/reference/forge-std/bound/) · [Foundry assume](https://www.getfoundry.sh/reference/cheatcodes/assume/) · [Foundry warp](https://www.getfoundry.sh/reference/cheatcodes/warp/)

## When an arithmetic property needs a bounded symbolic check

Start with the normal Forge suite. If sampling leaves a material arithmetic question open, isolate the same production helper and express the postcondition against an independent mathematical model. Record the tool version, exact invocation, input widths and ranges, preconditions, loop/call bounds, and solver timeout alongside the result.

For example, consider a downward-rounded quote `q = floor(amount × rate / 10^18)`. Restrict both unsigned inputs to `[0, 2^96 − 1]`. Their product fits in 192 bits, so a 256-bit test oracle can check both inequalities without wrapping:

```text
q × 10^18 ≤ amount × rate < (q + 1) × 10^18
```

Use mathematical integers or widened arithmetic for the assertion if `q` itself can be outside the expected range. Check that the helper returns successfully for every admitted input. Keep division by zero, larger operands, state changes and unsupported external calls explicit in the coverage limits. Save a concrete failing input as a Forge regression. Report a timeout or unexplored path as unresolved. Only claim the property for the explored domain.
