## Test Coverage Matrix

All existing checks below are **Unverified** at runtime. This review uses the supplied source only.

| Behavior | WeakBaseline | HardenedSuite |
|---|---|---|
| Deposit | Checks one saver’s credit. Incorrect aggregate accounting or a missing event could pass. (`WeakBaseline.t.sol:15–21`) | Checks exact payer, custody, individual claim, and aggregate deltas. Covers one wei and zero, with `ZeroAmount()` from the vault and unchanged state on rejection. (`HardenedSuite.t.sol:20–37, 54–59, 77–88`) |
| Withdraw | Accepts any revert from the empty fixture, including a panic or the wrong custom error. A vault that always rejects withdrawals could pass. (`WeakBaseline.t.sol:23–26`) | Checks exact payout and accounting at the cap. Checks vault-origin errors `ZeroAmount()`, `WithdrawalLimit(cap + 1, cap)`, and `InsufficientSavings(1, 0)`, with unchanged snapshots and preservation of the funded saver’s claim in the last case. (`HardenedSuite.t.sol:39–59, 90–127`) |
| Events and valid fuzz | No assertions. (`WeakBaseline.t.sol:15–26`) | Matches the vault emitter, signature topic, indexed account, and amount data for `Deposited` and `Withdrawn`. Fuzzes one funded actor’s deposit and withdrawal within live balance, claim, and cap bounds. (`HardenedSuite.t.sol:24–51, 129–143`) |
| Stateful accounting and exit | No sequence checks. (`WeakBaseline.t.sol:11–26`) | Two actors, seeded deposit, and targeted deposit/withdraw selectors. Checks `totalSavings = sum of claims = observed receipts − observed payouts`, custody ≥ claims, and custody plus actor balances = initial funding. The exit hook drains claims in capped installments and checks zero residual custody. (`HardenedSuite.t.sol:146–215, 240–289`) |

The handler counts each invocation as an attempt, then records a completed transition or an eligibility skip. Deterministic tests exercise both directions and both skip paths. Optional metrics exclude the setup deposit, and direct exit calls bypass the counters. The source requests fail-on-revert for the default profile. Resolved configuration, campaign depth, selector successes, and branch coverage are unverified. (`HardenedSuite.t.sol:162–194, 218–289`)

## Highest-value next tests

1. **Rejected payout and recovery.** Use a funded contract recipient that declines payment. Assert vault-origin `PayoutFailed()` and full rollback of both balances and both claim fields. Enable receipt and verify the same claim remains redeemable. (`SimpleSavings.sol:25–35`)
2. **Accounting during a successful callback.** Have an accepting recipient observe its claim and `totalSavings` during receipt. Assert both debits are already visible and settlement succeeds. Current helpers inspect state only before and after the call. (`SimpleSavings.sol:28–35`, `HardenedSuite.t.sol:39–51`)
3. **Independent cap and nonzero insufficient claim.** Pin the `2 ether` boundary independently of the getter. With both savers funded, request one wei above the caller’s positive claim within the cap, verify the exact error and both positions, then withdraw the exact claim. (`SimpleSavings.sol:14, 25–32`, `HardenedSuite.t.sol:68–75, 90–127`)
