**Disposition — Block production release pending verification.** The supplied `MiniVaultSwap.sol` shows caller-bound credit, exact settlement, and swap bounds. No vulnerability was confirmed from the excerpt. The review was static. No revision identifier, resolved dependencies, deployment configuration, bytecode, or test results were supplied.

### Observed controls

| Control | Source evidence |
|---|---|
| Configuration | The constructor rejects identical tokens, zero quote age, and dependencies without deployed code. Token and oracle addresses and quote age are immutable. The shown contract exposes no administrative configuration or upgrade entry point. `MiniVaultSwap.sol:L33–L86` |
| Deposit authorization | Plain deposits pull from and credit `msg.sender`. The permit path checks amount and deadline before requesting approval for the caller, vault, and exact amount. A reverting permit can proceed only with sufficient existing allowance. Both paths still require the transfer and exact receipt before credit increases. `MiniVaultSwap.sol:L50–L66, L88–L95` |
| Custody and settlement | Deposits verify the vault’s exact input increase. Withdrawals and swaps debit only the caller’s available credit before payout. `SafeERC20` is used for transfers, and payout verifies both the vault’s exact loss and the caller’s exact gain. A failed payout reverts the debit. `MiniVaultSwap.sol:L68–L85, L88–L113` |
| Swap bounds | The swap rejects expired orders and zero, future-dated, or stale oracle observations. `Math.mulDiv` computes a floor quote in output base units. Exact payout makes the nonzero `minimumOut` a bound on actual receipt. `MiniVaultSwap.sol:L10–L13, L74–L85, L105–L113` |
| Reentrancy | All four state-changing entry points use the inherited transient guard across token and oracle interactions. The public `credit` getter remains observable during settlement. `MiniVaultSwap.sol:L8, L17, L37, L50–L85` |

### Remaining verification

- **Build and chain.** Pin the compiler, OpenZeppelin version, and production EVM profile. Inspect resolved imports and creation/runtime bytecode. Verify EIP-1153 and any emitted `PUSH0` on each target. Test callback rejection, successful same-transaction reuse, and revert cleanup. `MiniVaultSwap.sol:L2–L8, L50–L85`
- **Tokens and reserves.** Verify deployed token behavior, upgrade and freeze authority, and permit nonce, domain, and expiry enforcement. Test valid permit, allowance fallback, insufficient allowance, inexact transfers, and insufficient output liquidity. Assert input custody covers aggregate credit and failed operations preserve balances and credit. Confirm integrations can tolerate in-flight credit reads. `MiniVaultSwap.sol:L37, L54–L72, L83–L113`
- **Oracle and pricing.** Verify the deployed feed’s independence, update authority, decimal normalization, freshness policy, and manipulation resistance. The timestamp checks establish freshness bounds. Price correctness depends on the feed. Test deadline and quote-age boundaries, the first payable input, and exact minimum settlement. `MiniVaultSwap.sol:L10–L13, L39–L47, L74–L85`
