`HardenedSuite` substantially improves coverage. The highest-value next test is a rejected payout, because it exercises rollback after both accounting entries have already been debited. (SimpleSavings.sol lines 31–35)

### Suite comparison

- `WeakBaseline` checks one depositor’s recorded savings and accepts any revert on an unfunded withdrawal. A regression that returns the wrong error would still pass, and the suite never checks a successful payout. (WeakBaseline.t.sol lines 15–26)
- `HardenedSuite` checks exact asset and claim deltas, vault-emitted events, boundary amounts, and specific revert data with state preservation. It also fuzzes valid deposit and withdrawal pairs and checks aggregate claims, solvency, conservation, and full exit across two EOAs. The handler bounds actions to valid amounts and skips ineligible actors, so the invariant campaign exercises successful flows and skips. (HardenedSuite.t.sol lines 20–60, 68–143, 162–194, 202–215, 240–259, 273–289)

### Highest-value next tests

1. **Rejected payout and retry.** Use a contract saver that can reject incoming ETH. Expect the vault’s `PayoutFailed` error and assert that the recipient balance, vault balance, individual claim, and total claims are unchanged. Enable receipt and retry the same withdrawal to verify the claim remains redeemable. (SimpleSavings.sol lines 28–35, HardenedSuite.t.sol lines 54–60, 68–74)
2. **Accounting during a recipient callback.** Use a contract saver that accepts payment and records its claim and `totalSavings` inside the callback. Assert that both already reflect the debit, then verify the final payout, accounting, and event. The source places both debits before the external call. The existing EOA tests observe state after the call returns. (SimpleSavings.sol lines 31–35, HardenedSuite.t.sol lines 39–51, 68–74, 202–208)
3. **Pin the specified cap.** Assert `MAX_WITHDRAWAL() == 2 ether` directly. The boundary tests and handler derive their limits from the implementation, so they can accept certain unintended changes to the cap. (SimpleSavings.sol lines 14, 27, HardenedSuite.t.sol lines 68–74, 90–114, 180–182)
4. **Check insufficient savings with a positive claim.** Fund both savers and have one request one wei more than their own claim, within the cap and with enough ETH in vault custody. Assert the exact `InsufficientSavings` arguments and preservation of both claims and balances. The existing isolation test checks only a caller with zero savings. (SimpleSavings.sol lines 25–32, HardenedSuite.t.sol lines 117–127)
