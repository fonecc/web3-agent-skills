## Test Coverage Matrix

All existing checks below are **implemented in source and unverified at runtime**.

| Scope | WeakBaseline | HardenedSuite |
|---|---|---|
| Deposit | Checks one caller’s credit after a 1 ETH deposit. Incorrect aggregate accounting or a missing event could pass. `WeakBaseline.t.sol:15–21` | Checks a 1 wei deposit, Bob’s untouched claim, and `ZeroAmount()` from the vault on zero deposit. Success checks exact payer, custody, caller claim, and total claim deltas. `HardenedSuite.t.sol:24–37, 77–88` |
| Withdrawal | Accepts any revert on a fresh vault, including an unrelated panic. `WeakBaseline.t.sol:23–26` | Pays exactly at the cap and checks unchanged balances and claims after vault-originated `ZeroAmount()`, `WithdrawalLimit(cap + 1, cap)`, and `InsufficientSavings(1, 0)`. The last case checks Alice’s funded claim too. `HardenedSuite.t.sol:39–60, 90–127` |
| Events and stateless fuzz | No assertions. `WeakBaseline.t.sol:15–26` | Success helpers match the vault emitter, signature topic, indexed account, and amount data for `Deposited` and `Withdrawn`. Fuzzing bounds deposits by actor funds and withdrawals by `min(deposit, cap)`, then checks residual claims and actor-plus-vault conservation. `HardenedSuite.t.sol:24–51, 129–143` |
| Stateful accounting and exit | No campaign. `WeakBaseline.t.sol:8–27` | Two targeted actions over two eligible actors. `totalSavings = Alice claim + Bob claim = observed receipts − observed payouts`. Custody covers claims, and custody plus actor balances equals initial funding. Per action, attempts equal successes plus skips. Deterministic tests exercise both actions and skip paths. The exit hook drains claims in capped chunks outside handler counts. `HardenedSuite.t.sol:162–215, 218–289` |

## Highest-value next tests

1. **Rejected payout and rollback.** Use a funded contract saver that rejects payment. Assert vault-originated `PayoutFailed()` and exact restoration of recipient balance, vault custody, caller claim, and total claims. This covers the late failure after both ledger writes. `SimpleSavings.sol:28–35`
2. **Successful contract payout and callback-visible accounting.** Use an accepting receiver that observes its claim and total savings during receipt. Assert both already reflect the debit, then check final payout and event. This covers the external-call boundary beyond the labeled EOA fixtures. `SimpleSavings.sol:31–35`, `HardenedSuite.t.sol:68–74, 202–209`
3. **Independent cap and funded claim edge.** Pin the expected cap to 2 ETH because the current boundary tests derive it from the getter. With both savers funded, give Alice a 1 wei claim, check `InsufficientSavings(2, 1)` with full rollback, then withdraw her exact claim and verify Bob’s position. `SimpleSavings.sol:14, 25–29`, `HardenedSuite.t.sol:74, 90–127`

Compilation, coverage, resolved profile, and campaign activity remain unverified. The source declares default-profile fail-on-revert and optional metrics that subtract the setup deposit. `HardenedSuite.t.sol:258–275`
