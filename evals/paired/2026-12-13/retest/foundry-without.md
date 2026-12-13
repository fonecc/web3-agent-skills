The highest-value next test is a rejected payout. `HardenedSuite` covers the withdrawal input guards, but the branch where a recipient rejects payment is untested in the supplied code. That branch matters because the vault updates both accounting entries before attempting payment. (`SimpleSavings.sol` 25–35, `HardenedSuite.t.sol` 90–143)

**What the suites establish**

- `WeakBaseline` checks a single deposit’s account credit and accepts any revert from an unfunded withdrawal. A withdrawal implementation that always reverts could pass both tests. (`WeakBaseline.t.sol` 15–26)
- `HardenedSuite` checks event emitter and payload, exact native-asset and accounting deltas, and precise custom errors with unchanged state for the covered failures. It exercises the exact cap, one wei above it, and an unfunded caller while another saver has funds. Its single-actor fuzz test generates valid deposit and withdrawal pairs. (`HardenedSuite.t.sol` 20–60, 77–143)
- The invariant suite adds two-actor sequences, observed-flow accounting, solvency, fixture conservation, and full exit. The handler bounds calls to eligible positive amounts, so those sequences exercise successful operations and skips. The supplied text includes optional metrics collection, but no run output establishing how often either action succeeded. (`HardenedSuite.t.sol` 162–194, 202–215, 240–289)

**Next tests, in priority order**

1. **Rejected payout and recovery.** Use a receiver that can reject and later accept payment. Assert the vault’s exact `PayoutFailed` error and unchanged recipient balance, vault balance, recipient claim, and total claims. Then enable receipt and verify the same withdrawal pays exactly once. (`SimpleSavings.sol` 31–35, `HardenedSuite.t.sol` 54–60)
2. **Failure after both savers have funded positions.** Give one saver a positive claim smaller than a withdrawal request within the cap. Check `InsufficientSavings(requested, available)` with the nonzero available amount and verify both claims and custody stay unchanged. Then withdraw the exact available amount and verify the other saver’s claim is preserved. (`SimpleSavings.sol` 26–35, `HardenedSuite.t.sol` 117–143, 173–183)
3. **Pin the specified cap independently.** Assert `MAX_WITHDRAWAL()` equals `2 ether` and check the boundary against that fixed value. The current expectations derive from the contract getter, so a change to the constant could pass the boundary tests. (`SimpleSavings.sol` 14, 27, `HardenedSuite.t.sol` 68–75, 90–115)
