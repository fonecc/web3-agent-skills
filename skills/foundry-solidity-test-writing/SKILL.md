---
name: foundry-solidity-test-writing
description: Builds compile-ready Solidity tests with explicit coverage, precise revert and event assertions, and deterministic fixtures. Use when writing or upgrading Foundry tests, running Forge fuzzing, designing stateful invariant handlers, checking reverts and events, pinning mainnet fork tests, or improving contract coverage. Exclude Hardhat or JavaScript tests and Anchor Rust tests.
license: MIT
metadata:
  author: "0xF1"
  version: "2.1.0"
  tags: "foundry, forge, solidity, unit-testing, fuzzing, invariants, fork-testing, coverage"
---

# Foundry Solidity Test Writing

Use this skill to write or improve Solidity tests for a Foundry project.
If the request also asks for a production Solidity change or audit, scope both deliverables at intake and use `solidity-contract-security-audit` for the contract work when available. Reading a contract to write tests alone stays in this skill.
Start from the resolved compiler, Foundry profile, `forge-std` version, and production interfaces.
Treat a passing assertion as evidence only for the property it actually checks.

## Test Architecture & Naming Standard

Follow the repository's existing layout when one is established. In a new suite, use these entry points.

| Layer | Directory | Purpose |
| --- | --- | --- |
| Unit and revert | `test/unit/` | Verify a single transition, exact error, effect, or calculation with controlled setup. |
| Integration | `test/integration/` | Exercise workflows and dependency boundaries with local fixtures. |
| Stateless fuzz | `test/fuzz/` | Check a general property over independent bounded input samples. |
| Stateful invariant | `test/invariant/` | Exercise sequences of state-changing actions through a handler, then verify system rules. |
| Fork | `test/fork/` | Verify dependency behavior against a named chain and a fixed historical state. |

Put shared collaborators in the project's existing helper or mock directory.
Keep local unit and integration groups runnable without RPC credentials.
Use a separate fork job or profile when CI requires archive access.

### Names describe observable behavior

| Test | Naming pattern | Example |
| --- | --- | --- |
| Unit, integration, or revert | `test_<Function>_When<Condition>_<Expected>` | `test_Deposit_WhenAmountIsZero_RevertsWithBounds` |
| Stateless fuzz | `testFuzz_<Property>` | `testFuzz_DepositConservesAssetsAndCreditsTheCaller` |
| Stateful invariant | `invariant_<SystemRule>` | `invariant_VaultIsSolventAndAssetsAreConserved` |
| Fork | Use the unit form and communicate the external dependency in the name or suite | `test_Redeem_WhenHistoricalVaultIsLiquid_SettlesAssets` |

State required conditions explicitly in the name or fixture.
Name actors by role, such as `alice`, `keeper`, or `authorizedOperator`.
Resolve deployment inputs once before the tested action.
Use `setUp` for deterministic shared construction. Keep scenario-specific state near the assertion that depends on it.

### Choose the smallest effective test

- Use a unit test when one exact input or boundary determines the result.
- Use a local integration test when a dependency, actor sequence, or asset behavior determines the result.
- Use stateless fuzzing when valid independent inputs should obey an arithmetic or authorization rule.
- Use a handler when a rule must hold across sequences of deposits, withdrawals, role changes, or other state transitions.
- Use a fork only when the property depends on deployed bytecode, real storage, or a historical protocol configuration.
- Record the effect under test so failures can be diagnosed from the test name and assertion messages.

### Give test files clear ownership of behavior

| Source behavior | Primary test owner | Useful companion |
| --- | --- | --- |
| A custom error before any effect | Unit revert test with the same fixture as the success case | An assertion that unchanged balances survived the rejected transition |
| An arithmetic boundary with many valid combinations | Bounded independent fuzz property | Deterministic tests for the exact minimum, maximum, and rounding thresholds |
| A cross-contract receipt or emitted event | Local integration test with the intended token semantics | A fork test when compatibility depends on a deployed implementation |
| Solvency across repeated operations | Stateful handler with observed net flows | A unit test that demonstrates both sides of the flow are reachable |
| Behavior tied to historical chain state | Pinned fork test | A local counterpart for the application's own checks and errors |

Put helpers beside the behavior they support and keep test fixtures deterministic.
When moving a test between layers, preserve the behavior covered and the command used to run it in CI.

## Non-Negotiable Testing Rules

### 1. Match the exact revert

- A bare `vm.expectRevert()` fails the review.
- For a parameterized custom error, compare the full payload using `abi.encodeWithSelector` or `abi.encodeWithSignature`.
- For a zero-argument custom error, use its exact selector. For legacy errors or panics, assert the expected payload or precise panic code.
- Assert the expected reverter on supported versions when multiple contracts can produce the same error.
- Resolve getters, calldata, and argument calculations before arming the expectation.
- Arm the expectation for the intended external boundary. For raw `call` status or returndata tests, capture both results directly.
- Compare the affected pre-state and post-state after rejection.
- For unchanged interfaces, keep error arguments and origin tied to the documented behavior.

### 2. Generate admissible fuzz inputs

- Prefer `bound(rawInput, min, max)` when the admissible input is a contiguous interval.
- Compute dynamic limits from the current fixture and selected actor, including balances, allowance, caps, remaining debt, or claim.
- Guard an empty interval before calling `bound`. Verify enabled preconditions in a fixture or expose an intentional handler skip.
- Use `vm.assume` sparingly for a narrow excluded value or a genuinely sparse predicate. Check rejection metrics and useful input distribution.
- Replace repeated filtering and highly selective assumptions with structured construction. Fix high rejection rates and `TooManyRejections` at the input generator.
- Cover branch edges with deterministic tests, including zero and maximum. Bound valid domains and test invalid domains separately.
- Preserve the minimized counterexample, input, and resolved profile when a property fails.

### 3. Assert the state, assets, and logs of every transition

- Capture the core state and affected account balances before the action.
- After a successful transition, assert the exact before/after delta and the aggregate state relation.
- Reconcile token or native balances across the participating accounts and known fee, mint, or burn destinations. Use observed token deltas where transfer semantics vary.
- Verify each documented event with `vm.expectEmit` and all four booleans written explicitly. Include the emitter when the available overload supports it.
- Emit the reference event in the test before executing the subject call.
- For a successful action that intentionally emits no event, mark it explicitly in the matrix and verify log absence when it is part of the interface.
- For a rejected action, assert the promised unchanged state and balances. Use direct log observation only where absence is an explicit property.
- For flows with no asset movement, state the conservation scope and assert relevant unchanged balances when funds are present.
- In event-heavy paths, specify whether the assertion covers ordered relevant events or exactly the full event set.

### 4. Pin every fork

- Use `vm.createSelectFork(rpc, blockNumber)` with an explicit, checked-in block number.
- Read the endpoint through the environment or a Foundry alias that interpolates an environment variable.
- Keep credentials out of source, command history, traces, and diagnostic output.
- Verify the selected fork, expected chain ID, block number, and required deployed code or configuration before the test.
- Use archive-capable RPC for historical state and isolate fork tests from the local suite.
- Update the block intentionally when you need newer behavior and re-verify the expected fixture state.
- Report skipped, unavailable, or unrun fork checks separately from local results.

### 5. Scope caller overrides deliberately

- `vm.prank(actor)` applies to the next eligible call, including getters and static calls.
- Prepare every external read and nested argument before arming the prank.
- Place the intended external subject call immediately after the one-shot prank.
- Use `vm.startPrank(actor)` and `vm.stopPrank()` for a deliberate multi-call sequence by one actor.
- End persistent impersonation before switching actor, executing unrelated assertions, or returning from a handler.
- Use narrow impersonation in a local or forked EVM with named fixtures. Confirm the asserted actor in balances, caller-specific state, or emitted topics.
- Account for proxy and delegatecall behavior when checking the effective sender.

## 5-Step Test Generation Workflow

### 1. Read the contract and extract transitions and invariants

- Locate external entry points, modifiers, inherited hooks, errors, and events.
- Read the actual implementation and resolved dependency version used by tests.
- State the valid initial conditions and the required actor for each transition.
- Record which quantities are in asset units, shares, basis points, or time.
- Trace accounting across dependencies, including fees, refunds, queued actions, and permitted asset minting or burning.
- Define what stays unchanged on rejection and what events are observable on success.
- Identify the system rules that survive repeated actions, including solvency, conservation, and precisely scoped share-price properties.
- Establish the production compiler, optimizer, EVM target, and relevant Forge profile.
- Check the intersection of pragmas across the test, subject and their imports. The examples use `^0.8.24` (below 0.9). Keep an existing 0.8 project pinned. For a 0.9 project, adapt the assertions to the project's syntax and verify that Forge, `forge-std` and the dependency graph compile together. Report conflicts before changing pins or claiming compatibility.

**Exit evidence.** List the state machine, authority boundaries, effects, and the intended invariants.

### 2. Build the Unit, Revert, Fuzz, and Invariant matrix

- Put each material public transition in the Test Coverage Matrix.
- Use deterministic positive and negative cases for critical checks.
- Include authorized and unauthorized actors where the effect is privileged.
- Use fuzz tests for independent quantitative relationships across the intended valid input domain.
- Use handler sequences for rules whose correctness depends on earlier calls or changing state.
- For integration tests, identify which dependency behavior requires a faithful local mock or a historical fork.
- Record each expected event, the fields being compared, and the error payload where applicable.
- Mark infeasible branches and scope limits with the reasoning needed to review them.

### Connect the matrix to the specification

- Include each meaningful branch in amount, authority, deadline, and dependency policy checks.
- Pair each expected error with a valid baseline whose inputs differ only where needed to reach the rejected branch.
- Identify values supplied by the specification and independent expected calculations that can detect implementation regressions.
- For stateful checks, list actions that can increase or decrease the tracked quantity and the transitions that enable them.
- Record how exclusions affect the strength of the claim. An exact-transfer mock only supports claims about its agreed scope.
- Design fixtures so insufficient funding, approval, or role setup cannot silently stand in for the error being tested.

**Exit evidence.** Every chosen test has a named function or transition, input condition, expected result, and property.

### 3. Write readable fixtures and actor roles

- Reuse test fixtures, interfaces, assertion helpers, and remappings already established in the project.
- Construct the subject and its dependencies with explicit values for limits, balances, approvals, and time.
- Use stable labeled actors from `makeAddr`. Fund and approve only the required amounts where the test models an allowance boundary.
- For a handler, keep a finite set of actors and select among eligible actors using current fixture state.
- Split valid state-changing actions from exact-revert tests. Reconcile attempts = successes + skips per selector and exclude setup calls from campaign totals.
- Account for opening custody in the ghost model. Seed it before counting generated actions, or subtract the post-setup counter snapshot from final totals.
- Record ghost amounts from independently observed flows after successful calls. Keep track of donations, fees, yield, and burns if those actions are in scope.
- Make the approach to dependency behavior visible. A synthetic exact-transfer token is suitable for simple accounting; fee-bearing or callback cases need their own explicit fixture policy.
- Keep assertion helpers scoped to the real state and asset deltas. Use a separate mutation-focused assertion if it confirms a distinct property.

**Exit evidence.** A reader can tell who acts, which preconditions hold, and how state and assets are measured.

### 4. Cover boundaries and interaction behavior

| Boundary | Coverage target |
| --- | --- |
| Zero and one | Verify the intended no-op, exact error, or smallest permitted action. |
| Maximum and just beyond | Test the actual protocol cap, balance, claim, or timestamp limit. Choose the largest representable input only when the interface supports it. |
| Rounding edge | Test dust, mixed decimals, and values on both sides of a division boundary. |
| Fee-on-transfer | Use a synthetic fee token and verify the credited balance delta or exact rejection for an unsupported asset. |
| Callback and reentrancy guard | Verify the expected guard state at the external boundary and the secured outcome using isolated defensive fixtures and state assertions. |
| Time and access | Cover just before, exactly at, and just after the deadline with the appropriate role. |
| Stateful reachability | Seed a position and exercise each major action. If users are promised redemption, also [test exit from sampled end states](references/fuzz-and-invariant-patterns.md#verify-redemption-after-a-sequence). |

Verify the expected effect on previously unaffected users and liabilities where that effect matters.
When a mock changes state during a call, check whether the subject observes receipt or merely requested input.
For a transition that can fail late, assert the rollback of the affected balances and state.

**Exit evidence.** Each chosen boundary has a dedicated assertion and an explicit expected state or error.

### 5. Run and verify

- Compile and run `forge test -vvv` using the project's selected local profile and scope.
- Start with the focused change while iterating, then run the relevant unfiltered local suites.
- Record the fuzz seed, runs and rejections. On failure, [replay the minimized input or sequence](references/fuzz-and-invariant-patterns.md#replay-a-failure) under the same conditions.
- Inspect stateful selector metrics, successes, skips and reverts. Exclude setup and end-of-run withdrawals from generated actions. Flag any required selector with no successful transitions.
- Re-run the stateful campaign with the chosen CI depth, runs, and revert policy.
- Run `forge coverage --report summary` or the repository coverage command. Use branch details or LCOV where the matrix still has gaps.
- Check that assertions exercise relevant production code. Coverage produced by inline teaching fixtures applies only to those fixtures.
- When evaluating test strength, [verify sensitivity](references/fuzz-and-invariant-patterns.md#check-assertion-sensitivity) with a small change to an isolated local fixture. A compile failure supplies no evidence that the assertion worked.
- Run fork tests only with the named block and available configured RPC. Report which pinned setup was used.
- Report test failures, skipped coverage, and which assertions are verified.

### Diagnose misleading results

| What you observe | What to inspect |
| --- | --- |
| Revert test passes unexpectedly after an unrelated change | Trace the actual call receiving the expectation and compare the full returned error data. |
| Fuzz campaign rejects many samples | Check relational preconditions, interval construction, and how the actor is selected before generating the amount. |
| A passing invariant has zero withdrawal successes | Inspect handler eligibility and selector call metrics, and run the deterministic reachability check. |
| Forks disagree across CI runs | Confirm the selected block, chain, deployed configuration, and archive access before adjusting assertions. |
| Coverage rises without new behavior being checked | Compare the matrix against uncovered branches and inspect whether new assertions can observe a regression. |

**Exit evidence.** Attach actual commands, test outcomes, and a coverage summary with remaining gaps.

## Progressive Reference Routing

Read only the relevant sections. Skip templates for isolated assertions or existing-suite reviews.

- [Fuzz and invariant patterns](references/fuzz-and-invariant-patterns.md) — choose input domains, time boundaries, actor selection, sequence reachability, ghost accounting and metrics.
- [Reverts, forks and cheatcodes](references/revert-fork-and-cheatcodes.md) — check error payloads, events, call depth, actors, pinned historical state and repeatable gas measurements.
- For new suites, adapt the standalone `forge-std` [unit and fuzz fixture](assets/test-suite-template.sol) or [stateful handler](assets/handler-invariant-template.sol) to the project's observable semantics. Rerun after adaptation.

## Output by scope

For a single assertion or focused question, answer directly with the relevant preconditions. For a suite or coverage review, begin with a **Test Coverage Matrix** before displaying Solidity or a diff.
For each row cite the test or helper, the assertion that detects a regression, and its execution status. Distinguish implemented checks from proposed additions.

When comparing existing suites, show what a weaker assertion would accept. Identify the checked error payload and the event emitter, topics and data fields for the relevant action. For stateful tests, write the accounting equation using the suite's observed flows. Explain how attempts, successful transitions and skips are counted even when run metrics are unavailable.

| Function or system property | Boundary and actor | Expected revert and arguments | State delta and balance check | Event or invariant | Test file and status |
| --- | --- | --- | --- | --- | --- | --- |
| `deposit(amount)` | Authorized depositor and amount one | None | Credit and custody each rise by one, payer falls by one | Exact `Deposited` emitter, topic, and data | `test/unit/VaultDeposit.t.sol` and observed status |
| `deposit(amount)` | Amount zero | `AmountOutOfRange(0, min, max)` | Claims and balances remain unchanged | Rejection prevents successful settlement | `test/unit/VaultDeposit.t.sol` and observed status |
| Vault solvency | Sequences of funded deposits and eligible withdrawals | Unexpected reverts fail the campaign | Net custody agrees with observed ghost flows | Assets cover summed liabilities | `test/invariant/Vault.invariant.t.sol` and observed status |

### Deliver complete test files

- Supply complete `.t.sol` files with resolved imports, deterministic setup, fixtures, and runnable assertions.
- If modifying an existing suite, preserve convention and compatibility while implementing the full test file changes.
- State separately whether companion helpers or the Foundry profile changed and why they are required.
- Give each critical assertion an observable consequence that would fail if production behavior regressed.
- For a requested code change, report the affected paths and include complete source when the user asks to see it.
- For an audit of a test suite, cite exact lines and explain which false positive, false negative, or coverage gap the change addresses.

### Include evidence for each layer

| Layer | Record in the handoff |
| --- | --- |
| Unit and integration | Test names, expected errors, state and balance assertions, and events covered |
| Stateless fuzz | Domain construction, accepted runs, rejected-sample checks, and any retained failing input |
| Stateful invariant | Selector metrics, actual runs and depth, ghost model, reachability, and any exit conditions and residual balances |
| Fork | Chain ID, fixed block, verified dependency assumptions, and execution status |
| Coverage and gas | Commands and profile, uncovered branches, and the baseline used for comparisons |

### Close on verified scope

- Use **Passed**, **Failed**, or **Unverified** for each material group.
- State the concrete blocker when source, dependencies, configuration, or RPC prevent a check.
- Retain exact failing test names and counterexamples where available.
- Describe remaining boundary or branch gaps with their impact on the claimed properties.
- Claim coverage improvement only after comparing relevant evidence with a baseline.
