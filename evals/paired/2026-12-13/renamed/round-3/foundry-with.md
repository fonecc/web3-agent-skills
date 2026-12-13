## Test Coverage Matrix

| Area | Checks visible in source | Execution |
|---|---|---|
| Weak baseline | Checks one depositor’s claim and accepts any withdrawal revert. A missing aggregate credit or a withdrawal function that always reverts could pass both tests. (WeakBaseline.t.sol 15–26) | Unverified |
| Hardened success | Checks a one-wei deposit and a cap-sized withdrawal, with exact caller and vault balance deltas and individual and aggregate claim deltas. Event expectations match the vault emitter, signature topic, indexed account, and amount data. (HardenedSuite.t.sol 20–52, 77–94) | Unverified |
| Hardened rejection | Checks vault-origin `ZeroAmount()` for both entry points, `WithdrawalLimit(limit + 1, limit)`, and `InsufficientSavings(1, 0)` for Bob while Alice holds funds. Snapshots check rollback, and the isolation case also checks Alice’s claim. (HardenedSuite.t.sol 54–60, 82–126) | Unverified |
| Fuzz and invariant | Stateless fuzzing selects one of two funded actors and bounds a valid deposit and withdrawal. The stateful handler targets eligible deposits and withdrawals. It checks `totalSavings = sum(actor claims) = observed receipts − observed payouts`, custody ≥ claims, and custody plus actor balances = initial funds. Exit checks drain both claims in capped chunks and require zero residual custody. (HardenedSuite.t.sol 129–143, 162–215, 240–255, 278–289) | Unverified |

For each selector, the handler checks `attempts = successes + skips`. Deterministic tests exercise both successful actions and both skip paths. Optional campaign reporting excludes the setup deposit, and exit withdrawals bypass handler counters. The source declares default-profile fail-on-revert. Compilation, resolved settings, campaign runs and depth, actual selector successes, and coverage remain unverified in this source-only review. (HardenedSuite.t.sol 218–249, 258–289)

## Highest-value next tests

1. **Rejected payout rolls back.** Use a funded contract recipient that rejects payment. Expect vault-origin `PayoutFailed()` and check that recipient and vault balances, the recipient’s claim, and total claims all match pre-call values. This covers the late failure after both ledger writes. (SimpleSavings.sol 31–35)
2. **Recipient observes updated accounting during payout.** Use a contract recipient that accepts payment and records the claim and total it observes during receipt. Assert both are already reduced, then verify exact settlement and the withdrawal event. The current fixtures use address-only actors. (SimpleSavings.sol 31–35, HardenedSuite.t.sol 68–74, 202–208)
3. **Pin the cap independently.** With sufficient savings, require success at `2 ether` and exact `WithdrawalLimit(2 ether + 1, 2 ether)` immediately above it. Getter-derived inputs can follow a regression in the cap constant. (SimpleSavings.sol 14, 25–29, HardenedSuite.t.sol 74, 90–114)
