## Test Coverage Matrix

| Behavior | Weak baseline | Hardened suite |
|---|---|---|
| Deposit | Checks one saver’s credit after depositing 1 ether. `WeakBaseline.t.sol:15–21` | Checks the 1 wei minimum, exact payer and vault balance changes, individual and aggregate credits, and the event’s emitter, account, and amount. Zero deposit checks the exact error and unchanged state. `HardenedSuite.t.sol:20–37, 54–60, 77–88` |
| Withdrawal | Accepts any revert on an empty vault, so an unrelated failure can satisfy the test. `WeakBaseline.t.sol:23–26` | Checks exact settlement and event at the cap, plus exact errors and unchanged state for zero, cap plus one, and an unfunded caller while another saver has funds. `HardenedSuite.t.sol:39–60, 90–127` |
| Fuzz and invariants | Two deterministic tests. `WeakBaseline.t.sol:15–26` | Bounds a valid round trip for one actor. A separate two-actor handler checks observed flows, solvency, conservation, and end-of-run exit. Deterministic tests exercise both actions and intentional skips. `HardenedSuite.t.sol:129–143, 162–194, 202–259, 273–289` |

## Highest-value next tests

1. **Rejected payout and rollback.** Give a contract recipient a funded claim and have it reject ETH. Assert the vault’s exact `PayoutFailed()` error, unchanged recipient and vault ETH balances, and unchanged individual and aggregate claims. Then let the recipient accept ETH and verify that the same claim pays out. This covers the late failure branch after both accounting writes. `SimpleSavings.sol:25–35`
2. **Successful recipient callback.** Use a receiver that observes the ledger during payout. Assert that its claim and `totalSavings` already reflect the debit when the receiver runs, then verify exact final settlement and another funded saver’s unchanged claim. The address-only fixtures leave this ordering untested. `SimpleSavings.sol:28–35`, `HardenedSuite.t.sol:68–74, 202–209`
3. **Pin the 2 ether cap independently.** Assert the literal cap and use it for the at-cap and one-wei-over cases. The existing tests read their expected limit from the vault, allowing a changed constant to shift both boundaries together. `SimpleSavings.sol:14, 27`, `HardenedSuite.t.sol:74, 90–115`
4. **Exercise a nonzero shortfall.** With both savers funded, give the caller a 1 wei claim and request 2 wei. Assert `InsufficientSavings(2, 1)` from the vault and unchanged balances and claims for both savers. The existing zero-claim case would also pass if the error always reported zero available. `SimpleSavings.sol:28–29`, `HardenedSuite.t.sol:117–127`

**Execution status — Unverified.** This was a source-only review. Compilation, test outcomes, coverage, and effective campaign settings and metrics remain unverified. The source shows a default-profile fail-on-revert directive and opt-in metrics reporting. `HardenedSuite.t.sol:258–275`
