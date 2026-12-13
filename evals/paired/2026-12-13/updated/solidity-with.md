**Release disposition: Block pending deployment verification.** The supplied `MiniVaultSwap.sol` shows caller-scoped accounting, exact payout checks, and swap bounds. No vulnerability was confirmed from the source alone. The deployed configuration, resolved dependencies, and runtime behavior remain unverified. No build or tests were run.

### Observed controls

- **Configuration.** The constructor fixes both tokens, the oracle, and the maximum quote age as immutables. It rejects identical tokens, zero quote age, and dependency addresses without code. The code-presence check establishes that the addresses contain code at construction. `MiniVaultSwap.sol:33–48`
- **Custody and settlement.** Deposits use `SafeERC20` and credit only the caller after the vault’s input balance increases by exactly the requested amount. Withdrawals and swaps debit the caller’s credit before payout. `_payExact` requires both the vault’s balance decrease and the caller’s balance increase to equal the payout. A failed payout reverts the debit. `MiniVaultSwap.sol:68–85, 88–113`
- **Optional permit.** The call binds the configured input token, caller as owner, vault as spender, and requested amount. Zero amount and expiry are checked before the permit. If permit fails, execution requires sufficient existing allowance and still runs the same transfer and receipt checks. Plain `deposit` provides an allowance-only route. `MiniVaultSwap.sol:50–65, 88–95`
- **Quote and slippage.** `swap` enforces the deadline and rejects zero rates and missing, future, or stale timestamps. `Math.mulDiv` computes the floor output using the oracle’s `1e18` base-unit convention. Output and the caller’s minimum must both be positive, and exact settlement enforces the quoted payout. `MiniVaultSwap.sol:10–13, 74–85, 105–113`
- **Reentrancy.** All four mutating entry points use the inherited transient guard. The public `credit` getter remains callable during token interactions. `MiniVaultSwap.sol:8, 17, 37, 50–85`

### Remaining verification

- Confirm deployment routing and constructor arguments, pinned OpenZeppelin and compiler versions, build profile, and creation/runtime artifacts. Verify EIP-1153 and other emitted opcode support on each target. Test nested-call rejection, lock cleanup after success and revert, and sequential calls in one transaction. `MiniVaultSwap.sol:2–8, 33–65`
- Verify oracle independence, update authority, decimal normalization, and the configured freshness window. Test timestamp and rounding boundaries, minimum output, and insufficient output inventory with debit rollback. `MiniVaultSwap.sol:10–13, 35–47, 74–85`
- Verify that configured tokens preserve truthful, exact balances and that input custody covers aggregate credit. Test transfer failure and mismatch, permit domain and nonce enforcement, allowance fallback, and rejection without sufficient approval. Check whether integrations rely on `credit` during settlement. `MiniVaultSwap.sol:37, 54–65, 88–113`
