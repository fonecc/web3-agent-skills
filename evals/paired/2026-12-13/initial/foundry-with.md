## Test Coverage Matrix

| Behavior | `WeakBaseline.t.sol` | `HardenedSuite.t.sol` |
|---|---|---|
| Deposit | Checks the caller’s claim after a 1 ETH deposit (15–21). | Tests a 1 wei deposit and zero rejection. Checks the exact event emitter, account and amount, plus payer, vault, individual claim and total claim deltas on success (20–37, 77–88). |
| Withdrawal | Accepts any revert on an empty vault, so an unrelated failure satisfies the test (23–26). | Checks exact payout and event at the cap. Checks exact vault errors and unchanged state for zero, cap plus one, and a caller with no claim while another saver has funds (39–60, 90–127). |
| Stateless fuzz | — | Bounds one actor’s deposit and withdrawal to valid amounts, then checks the residual claim and combined asset conservation (129–143). |
| Stateful accounting and exit | — | Seeds a two-actor handler, bounds valid actions, tracks observed flows and skips, and tests reachability deterministically. The invariant checks claim reconciliation, solvency and fixture conservation. Exit checks redeem both actors in capped chunks outside campaign counts (162–194, 202–289). |
| Payout failure | — | No rejecting recipient exercises `PayoutFailed` after the ledger debits (`SimpleSavings.sol` 31–35, `HardenedSuite.t.sol` 68–74, 202–209). |

## Highest-value next tests

1. **Rejected payout rolls back, then retry succeeds.** Use a funded contract recipient that initially rejects payment. Assert the vault’s exact `PayoutFailed` error and unchanged recipient and vault balances, recipient claim, and `totalSavings`. Enable receipt and retry to prove the original claim remains redeemable. This covers the only rejection after accounting writes. (`SimpleSavings.sol` 31–35)
2. **Pin the 2 ETH cap independently.** Use literal expectations for a successful 2 ETH withdrawal and an exact `WithdrawalLimit(2 ether + 1 wei, 2 ether)` with sufficient savings. The current tests derive both their inputs and expected error limit from the getter, so a changed constant can satisfy them. (`SimpleSavings.sol` 14, 25–29, `HardenedSuite.t.sol` 68–74, 90–115)
3. **Check isolation with two funded savers.** Give both nonzero claims. Request one wei more than the smaller claim while staying under the cap and within vault custody. Assert the full `InsufficientSavings` payload with the caller’s nonzero claim and compare both savers’ snapshots. Then redeem the caller’s exact claim and verify the other saver’s claim and balance. (`SimpleSavings.sol` 25–35, `HardenedSuite.t.sol` 117–127)

**Verification status — Unverified.** This was a source review. The default-profile fail-on-revert directive and optional metrics writer are present. Compilation, test outcomes, effective CI settings, campaign depth, and generated successes and skips remain unverified. (`HardenedSuite.t.sol` 258–275)
