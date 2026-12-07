## Test Coverage Matrix

| Property | Weak baseline | Hardened suite |
|---|---|---|
| Deposit | Checks the caller’s claim after a 1 ETH deposit. `WeakBaseline.t.sol:15–21` | Tests 1 wei and zero. Checks exact payer, vault, caller-claim, and total-claim deltas on success, plus the vault emitter, indexed account, and amount. Zero asserts `ZeroAmount` from the vault and unchanged state. `HardenedSuite.t.sol:20–37, 54–60, 77–88` |
| Withdrawal | Accepts any revert, so a panic or wrong error could pass. `WeakBaseline.t.sol:23–26` | Tests exact-cap payout, zero, cap plus 1 wei, and an unfunded caller while another saver has funds. Checks exact errors, arguments where applicable, vault origin, and unchanged state on rejection. Success checks exact payout, accounting, and event fields. `HardenedSuite.t.sol:39–60, 90–127` |
| Fuzz and invariants | No corresponding tests. `WeakBaseline.t.sol:11–27` | Fuzzes one valid deposit and withdrawal for a selected actor. The seeded two-actor handler targets only deposit and withdrawal, checks deterministic reachability, and reconciles observed flows, summed claims, solvency, and fixture conservation. `HardenedSuite.t.sol:129–143, 146–229` |

## Highest-value next tests

1. **Rejecting payout and rollback.** Use a funded contract saver that rejects ETH. Expect the vault’s exact `PayoutFailed()` and verify that the recipient balance, vault balance, caller claim, and total claims all equal their pre-call values. This covers the untested failure after both accounting writes. `SimpleSavings.sol:31–35`, `HardenedSuite.t.sol:68–74, 90–127`
2. **Accounting visible during payout.** Use a contract recipient that observes its remaining claim and `totalSavings` during receipt. Assert both already reflect the debit, then verify exact final settlement and the withdrawal event. The existing balance snapshots observe only before and after the call. `SimpleSavings.sol:31–35`, `HardenedSuite.t.sol:39–52`
3. **Independently pin the 2 ETH cap.** Assert the getter equals 2 ETH and test withdrawals at 2 ETH and 2 ETH plus 1 wei with sufficient savings. The current expectations derive from the getter, so an accidental constant change can move both test boundaries. `SimpleSavings.sol:14, 25–29`, `HardenedSuite.t.sol:68–75, 90–115`
4. **Exercise the positive-claim boundary.** With two funded savers, request 1 wei above the caller’s positive claim while staying under the cap. Assert exact `InsufficientSavings(requested, available)` and unchanged balances and claims for both savers. Then withdraw the exact claim and verify it clears. `SimpleSavings.sol:25–35`, `HardenedSuite.t.sol:117–143`

**Status — Unverified.** Compilation, unit and fuzz results, invariant runs and depth, selector metrics, and branch coverage remain unverified. The source configures fail-on-revert for the default profile and counts successful actions. Ineligible calls return without skip counters. `HardenedSuite.t.sol:148–181, 207–218`
