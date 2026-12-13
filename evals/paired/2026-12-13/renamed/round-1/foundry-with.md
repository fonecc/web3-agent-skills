## Test Coverage Matrix

All existing checks below are visible in source. Execution is **Unverified**.

| Property | WeakBaseline | HardenedSuite |
|---|---|---|
| Deposit | Checks one saver’s credit. Incorrect `totalSavings` or a missing event could pass. `WeakBaseline.t.sol:15–20` | Checks 1 wei, exact custody and payer deltas, individual and aggregate credits, and Bob’s untouched claim. Zero requires vault-origin `ZeroAmount()` and unchanged state. `HardenedSuite.t.sol:20–37, 54–60, 77–88` |
| Withdrawal | A bare revert expectation could accept an unrelated panic. `WeakBaseline.t.sol:23–25` | Checks exact payout and accounting at the cap. Rejections require vault-origin `ZeroAmount()`, `WithdrawalLimit(cap + 1, cap)`, or `InsufficientSavings(1, 0)` when Bob has no claim and Alice has funds. Checks rollback and preserves Alice’s claim in the isolation case. `HardenedSuite.t.sol:39–60, 90–127` |
| Events and stateless fuzz | No assertions. `WeakBaseline.t.sol:15–26` | Matches vault emitter, signature topic, indexed account, and amount data for `Deposited` and `Withdrawn`. Fuzzes one funded actor with deposit in `[1, balance]` and withdrawal in `[1, min(deposit, cap)]`, checking residual claim and conservation. `HardenedSuite.t.sol:24–52, 129–143` |
| Stateful accounting and exit | No campaign. `WeakBaseline.t.sol:8–27` | Seeds a claim, targets two actions, and includes deterministic reachability and skip checks. Per action, attempts = successes + skips. `totalSavings = Alice’s claim + Bob’s claim = observed receipts − observed payouts`; custody covers claims, and custody plus actor balances equals initial funds. The exit hook drains both claims in capped chunks outside handler counts. Optional metrics exclude the setup deposit. `HardenedSuite.t.sol:162–193, 202–289` |

## Highest-value next tests

1. **Payout failure and recovery.** Fund a contract saver whose receiver rejects payment. Require vault-origin `PayoutFailed()` and unchanged saver balance, vault custody, individual claim, and aggregate claims. Enable acceptance and verify exact settlement on retry. This covers the late failure after both ledger writes. `SimpleSavings.sol:28–35`
2. **Accounting visible during payout.** Use an accepting receiver that observes its claim and `totalSavings` during receipt. Assert both already reflect the debit, then verify final settlement. Current helpers observe only before and after the call. `SimpleSavings.sol:31–35; HardenedSuite.t.sol:39–52`
3. **Independent cap and funded claim boundary.** Pin the specified `2 ether` cap because current tests derive it from the getter. With a positive claim below the cap and another funded saver, require exact `InsufficientSavings(claim + 1, claim)` and unchanged balances and claims, then withdraw exactly the claim. `SimpleSavings.sol:14, 25–33; HardenedSuite.t.sol:68–75, 90–127`

The supplied text contains no resolved Forge profile, dependency version, execution results, coverage report, or campaign metrics. Selector successes, skips, reverts, runs, and depth remain unverified.
