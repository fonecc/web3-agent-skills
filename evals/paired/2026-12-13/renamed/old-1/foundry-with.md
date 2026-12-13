## Test Coverage Matrix

| Behavior | WeakBaseline | HardenedSuite | Execution |
|---|---|---|---|
| Deposit | Checks the caller’s claim after a 1 ETH deposit. An incorrect aggregate credit or missing event could pass. `WeakBaseline.t.sol:15–21` | Checks 1 wei, exact payer debit, vault receipt, individual and aggregate credit, and Bob’s zero claim. `HardenedSuite.t.sol:24–37,77–80` | Unverified |
| Successful withdrawal | No success case. `WeakBaseline.t.sol:15–26` | Checks payout and matching custody and claim debits at the cap. Stateless fuzzing selects one actor and bounds withdrawal by the deposit and cap. Both success helpers match the vault emitter, event signature, indexed account, and amount data. `HardenedSuite.t.sol:24–52,90–94,129–143` | Unverified |
| Rejections | A bare revert expectation accepts a panic or wrong error. `WeakBaseline.t.sol:23–26` | Expects vault-originated `ZeroAmount()` for both entry points, `WithdrawalLimit(cap + 1, cap)` for a funded caller, and `InsufficientSavings(1, 0)` for Bob while Alice has funds. Verifies unchanged balances and claims. `HardenedSuite.t.sol:54–59,82–127` | Unverified |
| Stateful accounting and exit | No sequence checks. `WeakBaseline.t.sol:11–26` | Checks `totalSavings = Alice claim + Bob claim = observed receipts − observed payouts`, custody ≥ claims, and custody plus actor balances equals initial funding. Exit drains claims in capped installments and checks zero residual custody in this fixture. `HardenedSuite.t.sol:240–259,278–289` | Unverified |

The handler targets two valid-action selectors and increments attempts on entry, successes after verified settlement, and skips when neither actor is eligible. Deterministic cases exercise both directions and skips. Optional metrics subtract the setup deposit, and direct exit calls bypass the counters. The source declares fail-on-revert for the default profile. Actual selector successes, skips, runs, depth, resolved configuration, and coverage remain unverified. `HardenedSuite.t.sol:162–195,202–237,240–275`

## Highest-value next tests

1. **Rejected payout and recovery.** Fund a contract saver whose receive hook rejects payment. Assert the exact vault-originated `PayoutFailed()` and rollback of recipient balance, custody, individual claim, and total claims. Enable acceptance and retry to prove the claim remains redeemable. This exercises the uncovered failure after accounting writes. `SimpleSavings.sol:31–35`
2. **Accounting visible during payout.** Use a receiver that only observes the vault during its callback. Assert its claim and total claims already reflect the debit, then check exact settlement. Post-call snapshots cannot establish that ordering. `SimpleSavings.sol:31–35`, `HardenedSuite.t.sol:39–52`
3. **Pin the cap and test a positive claim shortfall.** Anchor the cap to `2 ether`; the current boundary tests derive it from the getter. Give Bob a positive claim below the cap, request one wei more, assert exact `InsufficientSavings(requested, available)` and unchanged snapshots, then withdraw his exact claim. `SimpleSavings.sol:14,25–29`, `HardenedSuite.t.sol:74,90–94,105–127`
