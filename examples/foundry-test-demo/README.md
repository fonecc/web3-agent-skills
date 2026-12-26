# Simple Savings Test Comparison

## First run

From the checkout root, run the regression checks with Node.js 24, Git and Foundry 1.7.1.

```sh
node examples/foundry-test-demo/event-regression.mjs
```

The runner uses Solidity 0.8.24, one Forge thread and seed `0x21` in a fresh temporary workspace. It reuses a local forge-std installation or fetches v1.16.1. CI uses v1.16.1. All 12 original tests and seven tests from the distributed [unit](../../skills/foundry-solidity-test-writing/assets/test-suite-template.sol) and [invariant](../../skills/foundry-solidity-test-writing/assets/handler-invariant-template.sol) templates must pass.

The runner changes one behavior at a time in disposable copies. It checks each failure against the expected test and reason, restores the sources and reruns all 19 tests. CI uses the same command.

| Change | Expected observation |
| --- | --- |
| Log zero for a withdrawal of 2 ETH | Both weak tests pass. The hardened event assertion detects the wrong data. |
| Report zero as the requested amount in `WithdrawalLimit` | The exact revert check expects the cap plus one wei. |
| Leave one extra wei in aggregate claims | The withdrawal test reports an incorrect total claim delta. |
| Reject full redemption in the invariant template | The partial withdrawal still works. The deterministic final exit fails on the remaining 1 ETH claim. |
| Skip every generated withdrawal in the savings handler | The accounting invariant passes. The runner rejects the campaign because no withdrawal succeeded. |

### Which calls count?

The savings campaign reconciles attempts, successful transitions and skips for each selector with Forge across 32 runs of depth 32. Setup and final withdrawals are excluded. The template opens a position through the same deposit helper used by the handler, preserving the initial receipt in ghost accounting while starting the campaign counters at zero. Its deterministic test checks the counters before generated actions and after closing all positions.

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
