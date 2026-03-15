# Simple Savings Test Comparison

The two suites target the same [SimpleSavings](SimpleSavings.sol) contract. Compare their assertions in about 30 seconds or run both suites with Foundry and Solidity 0.8.24.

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

Compare [WeakBaseline.t.sol](WeakBaseline.t.sol) with [HardenedSuite.t.sol](HardenedSuite.t.sol). Ask [Foundry Test Patterns](../../skills/foundry-test-patterns/SKILL.md) to produce a coverage matrix before reviewing the hardened suite. The demo runs entirely on a local EVM.
