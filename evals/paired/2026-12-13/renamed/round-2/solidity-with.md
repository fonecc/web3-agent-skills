**Release disposition: Block pending deployment verification.** I used the supplied Solidity review guidance to inspect `MiniVaultSwap.sol`. The source establishes caller-scoped accounting and exact settlement checks. No vulnerability was confirmed from the supplied text. The repository revision, resolved dependencies, production artifact, deployment configuration, and runtime tests remain unverified.

### Controls observed in source

| Control | Evidence |
|---|---|
| Configuration and authority | The constructor fixes both token addresses, the oracle, and maximum quote age as immutables. It rejects identical tokens, zero quote age, and dependency addresses without code. The shown contract defines no administrative setters or upgrade entry points. `MiniVaultSwap.sol:L33–L48, L50–L86` |
| Custody and settlement | Deposits pull from the caller and credit that caller only after the vault measures an exact receipt. Withdrawals and swaps debit only the caller’s available credit before payout. `SafeERC20` wraps transfers, and payouts require both the vault’s decrease and the caller’s increase to equal the requested amount. A payout revert rolls back the debit. `MiniVaultSwap.sol:L68–L72, L83–L114` |
| Optional permit | The entry point checks amount and deadline before calling permit with the input token, caller as owner, vault as spender, and requested amount. The catch requires sufficient existing allowance. The transfer and receipt checks run outside the catch, and plain `deposit` supports existing approval. `MiniVaultSwap.sol:L50–L65, L88–L95` |
| Pricing and slippage | Swaps enforce expiry and reject zero rates and missing, future, or stale timestamps. `Math.mulDiv` computes the floor quote in output base units at `1e18` scale. The nonzero minimum applies to actual receipt because payout must match the quote exactly. `MiniVaultSwap.sol:L10–L13, L74–L85, L105–L113` |
| Reentrancy | All four state-changing entry points use `nonReentrant`, covering permit and token interactions across the shared credit ledger. `MiniVaultSwap.sol:L8, L17, L50–L86` |

### Remaining verification

- **Build and chain.** Pin the compiler, EVM target, build settings, and OpenZeppelin version. Inspect creation and runtime artifacts and confirm EIP-1153 and any other emitted opcode requirements on each target. Verify callback rejection, rollback, and sequential calls within one transaction. `MiniVaultSwap.sol:L2–L8, L50–L86`
- **Dependencies and solvency.** Confirm deployed addresses, token balance and transfer semantics, and permit domain and nonce handling. Verify oracle independence, update authority, units, and freshness policy. Reconcile aggregate credit against input custody and confirm output funding. Insufficient output inventory can prevent swaps. `MiniVaultSwap.sol:L33–L65, L74–L114`
- **Boundary tests.** Verify approval fallback, rejection without authorization, and unchanged balances and credit after failed settlement. Cover inexact transfers, insufficient inventory, expiry and freshness edges, mixed decimals, and the first input that rounds to a payable output. `MiniVaultSwap.sol:L54–L65, L74–L114`
