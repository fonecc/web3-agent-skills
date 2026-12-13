## Security review

No security findings were confirmed in the supplied `MiniVaultSwap.sol` under its stated exact-transfer token and independent oracle assumptions. **Deployment remains blocked pending verification of the build, target chain, and configured dependencies.** This was a source-only review. No build, deployment artifacts, or test results were supplied.

## Observed controls

- **Configuration and authority.** The constructor requires distinct tokens, a nonzero maximum quote age, and code at each dependency address. Token addresses, oracle address, and quote age are immutable. The supplied contract defines no admin, pause, or upgrade entry point. Deposits credit `msg.sender`, withdrawals and swaps debit only that caller’s credit, and payouts go to the same caller. `MiniVaultSwap.sol:33–48, 68–85, 88–112`
- **Permit and allowance.** The permit path checks positive amount and deadline before calling the configured input token. It binds owner to `msg.sender`, spender to the vault, and value to the deposit amount. A reverted permit requires independently sufficient allowance. Both branches still execute the same transfer and receipt check, and plain `deposit` provides an allowance-only route. `MiniVaultSwap.sol:50–66, 88–95`
- **Custody and reentrancy.** All four mutating entry points use `nonReentrant`. Deposits use `SafeERC20` and credit only an exact increase in vault balance. Withdrawals and swaps debit before payout. Payouts require both the vault’s decrease and the caller’s increase to equal the amount, with failure reverting the debit. `MiniVaultSwap.sol:8, 17–18, 50–85, 88–113`
- **Quote and settlement bounds.** Swaps enforce a caller deadline and reject zero rates and zero, future, or stale timestamps. The quote uses `Math.mulDiv` to round down in output base units. A swap requires positive output and a positive caller minimum. Exact payout extends that minimum to measured receipt. `MiniVaultSwap.sol:10–13, 74–85, 105–113`

## Remaining verification

- **Build and chain.** Pin the compiler, OpenZeppelin version, and EVM target. Confirm reachable opcodes against each target chain, especially EIP-1153. Test callback rejection, lock cleanup after success and revert, and sequential calls in one transaction. `MiniVaultSwap.sol:2–8, 50–85`
- **Tokens and solvency.** Verify deployed token behavior and upgrade controls, truthful balances, exact settlement, and input backing of aggregate credit. Test rollback on short transfers or insufficient output inventory. Verify the input token’s permit domain, nonce, and expiry behavior, plus the allowance fallback. `MiniVaultSwap.sol:33–47, 54–65, 88–113`
- **Oracle and math.** Verify feed independence, updater authority, manipulation and deviation controls, base-unit scaling, and the configured age limit. Test timestamp boundaries, mixed decimals, the first payable input, and rollback below the minimum. Freshness checks alone leave price integrity unverified. `MiniVaultSwap.sol:10–13, 33–47, 74–85`
