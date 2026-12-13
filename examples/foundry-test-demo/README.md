# Simple Savings Test Comparison

## First run

From the checkout root, run the event comparison with Node.js 24, Git and Foundry 1.7.1:

```sh
node examples/foundry-test-demo/event-regression.mjs
```

The runner builds the original [SimpleSavings](SimpleSavings.sol) with Solidity 0.8.24, then changes the withdrawal event amount to zero in a temporary copy. It reuses a local forge-std installation or fetches v1.16.1. A successful run prints three results:

1. All 12 original tests pass. For each selector the runner prints attempts, successful state changes and skips over 32 runs of depth 32. It requires a successful generated action per selector and reconciles the totals with Forge, excluding setup and final withdrawals.
2. Both weak tests still pass with the incorrect event amount.
3. The hardened withdrawal test reports a log data mismatch between the expected amount and zero.

The runner checks the failing test's identity and reason before returning success. CI executes this same command on pushes and pull requests.

### Can each saver exit?

After every successful invariant sequence, `afterInvariant()` withdraws each remaining claim in chunks of at most 2 ETH. It checks each payment and requires zero claims and zero custody at the end. A deterministic test exercises both skip branches and then drains two 10 ETH positions. The result applies to these funded actors in a closed fixture without fees or outside deposits.

## Run the original suites individually

```sh
cd examples/foundry-test-demo
forge install foundry-rs/forge-std@v1.16.1 --no-git  # One-time setup
forge test --match-contract '^WeakBaseline$' -vv
forge test --match-contract '^(HardenedSuite|SavingsInvariantSuite)$' -vv
```

| Weak baseline | Hardened suite |
| --- | --- |
| One happy-path deposit checks a single storage field. | Deposit and withdrawal checks verify actual asset movement, claim deltas, and emitter and event arguments. |
| An unqualified revert assertion accepts any failure. | Error data is matched exactly and rejected transitions preserve balances and liabilities. |
| Fixed examples omit boundary and sequence coverage. | Tests cover zero, one wei, the withdrawal cap, the first value above it, and an unfunded saver. Bounded fuzzing and a stateful handler verify conservation and solvency. |

Compare [WeakBaseline.t.sol](WeakBaseline.t.sol) with [HardenedSuite.t.sol](HardenedSuite.t.sol). Ask [Foundry Solidity Test Writing](../../skills/foundry-solidity-test-writing/SKILL.md) to produce a coverage matrix before reviewing the hardened suite. The demo runs entirely on a local EVM.
