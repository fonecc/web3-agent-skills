The source shows controls for caller-scoped credit, exact transfers, reentrancy, and swap execution bounds. Deployment assurance still depends on the configured tokens, oracle, target chain, and available liquidity.

| Control | Observed in `MiniVaultSwap.sol` |
|---|---|
| Fixed configuration | The constructor requires distinct token addresses, deployed code at both token addresses and the oracle, and a nonzero quote age. It stores these settings as immutables. Lines 33–48. |
| Caller-scoped credit and permit | Deposits pull input tokens from `msg.sender` and increase that caller’s credit only after verifying the vault received the exact amount. Withdrawals and swaps debit only the caller’s credit, reject overdrafts, and pay the caller. The permit path checks the deadline, requests approval from the caller to the vault for the deposit amount, and requires sufficient existing allowance if permit reverts. Lines 54–72, 83–85, 88–112. |
| Reentrancy and payout integrity | All four state-changing entry points use the transient reentrancy guard. Withdrawals and swaps debit before payout. `SafeERC20` handles transfers, and payouts require both the vault’s balance decrease and the recipient’s increase to equal the amount. A failed payout reverts the debit. Lines 4–8, 16–18, 50–74, 83–85, 88–113. |
| Swap execution bounds | The swap checks the deadline and rejects zero rates and missing, future, or stale timestamps. `Math.mulDiv` computes output using the documented base-unit scale, rounding down. The swap requires a nonzero output and a positive caller-supplied minimum that the quote meets. Lines 10–13, 74–85. |

**Remaining verification**

- **Dependencies and deployment.** Confirm the deployed addresses, exact OpenZeppelin version and build settings, and target-chain support for transient storage. Constructor checks establish code presence. Token and oracle behavior, including any proxy upgrade authority, requires separate evidence. Lines 4–8, 16–18, 33–48.
- **Assets and reserves.** Verify truthful balance reporting, exact transfers, and the effects of rebases, pauses, and blacklists on credit backing and withdrawal availability. Confirm how output liquidity is funded and monitored. Swaps depend on the vault’s output balance at payout. Lines 16, 68–85, 88–113.
- **Oracle and boundary behavior.** Verify price integrity, update authority, scale, and the configured maximum age. Freshness checks establish timestamp bounds only. Validate deadline and freshness boundaries, rounding, permit fallback, callback resistance, and rollback on failed or inexact payouts. Runtime behavior remains unverified from the supplied source. Lines 10–13, 54–65, 74–85, 88–113.
