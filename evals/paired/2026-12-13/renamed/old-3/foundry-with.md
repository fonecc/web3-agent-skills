## Test Coverage Matrix

| Property | WeakBaseline | HardenedSuite | Execution |
|---|---|---|---|
| Deposit | Checks one caller’s credit. Incorrect aggregate accounting or a missing event could pass. `WeakBaseline.t.sol:15–21` | Checks a 1-wei deposit, Bob’s untouched claim, and exact payer, custody, individual claim, and total claim deltas. Checks `ZeroAmount()` and rollback for zero. `HardenedSuite.t.sol:24–37,54–59,77–88` | Unverified |
| Withdraw | Accepts any revert from an unfunded caller, including an unrelated panic. `WeakBaseline.t.sol:23–26` | Checks exact-cap payout and residual claim. Matches vault-originated `ZeroAmount()`, `WithdrawalLimit(limit + 1, limit)`, and `InsufficientSavings(1, 0)`, with unchanged snapshots and Alice’s funded claim preserved in the cross-account case. `HardenedSuite.t.sol:39–59,90–127` | Unverified |
| Settlement events and stateless fuzz | No checks. `WeakBaseline.t.sol:15–26` | Matches the vault emitter, signature topic, indexed account, and amount data for `Deposited` and `Withdrawn`. Fuzzes one valid deposit–withdraw pair, bounding withdrawal by the smaller of deposit and cap, and checks combined assets. `HardenedSuite.t.sol:24–51,129–143` | Unverified |
| Stateful accounting and exit | No checks. `WeakBaseline.t.sol:11–26` | For two actors, `totalSavings = summed claims = observed receipts − payouts`; custody covers claims, and custody plus actor balances equals initial funding. Exit drains claims in capped chunks and checks zero residual custody. `HardenedSuite.t.sol:202–215,240–259,278–289` | Unverified |

The handler counts each attempt, records ineligible calls as skips, and counts successful transitions after checking observed flows. The suite reconciles attempts with successes plus skips and includes deterministic checks for both outcomes. Optional metrics exclude the setup deposit and direct exit withdrawals. Forge and `forge-std` versions, resolved profile, campaign runs and depth, selector metrics, and branch coverage remain unverified. `HardenedSuite.t.sol:162–194,218–237,240–273,281–282`

## Highest-value next tests

1. **Rejected payout and recovery.** Use a funded contract recipient that rejects payment. Assert vault-originated `PayoutFailed()` and unchanged recipient and vault balances, recipient claim, and total claims. Then allow payment and verify exact redemption. This covers the late failure after both ledger writes. `SimpleSavings.sol:31–35`
2. **Accounting visible during payout.** Use a receiving contract that observes its claim and `totalSavings` during the payout callback. Assert both already reflect the debit, catching a write-order regression that final snapshots would miss. `SimpleSavings.sol:31–35`, `HardenedSuite.t.sol:39–51`
3. **Independent cap and funded shortfall.** Pin the expected cap at `2 ether` so a changed constant cannot move both boundary tests. Add a deterministic 1-wei full withdrawal and an under-cap request one wei above a nonzero claim, checking the exact available amount and unchanged state. `SimpleSavings.sol:14,25–29`, `HardenedSuite.t.sol:68–75,90–127`
