## Disposition

**Block production release pending build, chain, and integration verification.** This static review covered the supplied `MiniVaultSwap.sol` excerpt. No vulnerability was confirmed under the stated assumptions of curated exact-transfer tokens and an independent oracle. The deployed addresses, resolved dependencies, build artifacts, and test results remain unverified. (`MiniVaultSwap.sol` L4–17, L33–48)

## Observed controls

| Control | Source evidence |
|---|---|
| Configuration | The constructor fixes the token addresses, oracle, and maximum quote age as immutables. It rejects identical tokens, zero quote age, and dependency addresses without code. (`MiniVaultSwap.sol` L33–48) |
| Caller authorization and permit | Deposits pull from and credit `msg.sender`. Withdrawals and swaps debit that caller’s credit and pay the same caller. Permit binds the configured input token, caller, vault spender, amount, and deadline. A failed permit requires sufficient allowance, and both branches still execute the transfer and receipt check. Plain `deposit` provides an allowance-only route. (`MiniVaultSwap.sol` L50–74, L83–112) |
| Custody and reentrancy | All four state-changing entry points apply `nonReentrant`. `SafeERC20` deposits credit only after the vault receives exactly the requested amount. Withdrawals and swaps check available credit and debit before payout. Payout requires the vault’s balance to decrease and the caller’s balance to increase by exactly the payout amount. A failed settlement reverts the debit. (`MiniVaultSwap.sol` L8, L17–18, L50–56, L68–114) |
| Pricing and slippage | Swap enforces the caller’s deadline and rejects zero rates, zero or future timestamps, and stale quotes. `Math.mulDiv` computes the floor quote from the scaled base-unit rate. The quote must be positive and meet a positive `minimumOut`. Exact payout makes that bound apply to net receipt. (`MiniVaultSwap.sol` L10–13, L74–85, L105–113) |

## Remaining verification

- **Build and chain.** Verify the pinned compiler and OpenZeppelin sources, production `evmVersion`, emitted opcodes, and target-chain EIP-1153 support. Check guard cleanup after success and revert, callback rejection across entry points, and sequential calls in one transaction. (`MiniVaultSwap.sol` L2–8, L50–86)
- **Oracle and liquidity.** Verify the deployed feed’s independence, update authority, units, freshness configuration, and applicable deviation or L2 sequencer protections. Verify output reserve funding and that insufficient reserves revert without consuming credit. (`MiniVaultSwap.sol` L10–13, L33–48, L74–85, L105–113)
- **Token and accounting behavior.** Verify exact-transfer and stable-balance behavior, token upgrade authority, and permit domain, nonce, and expiry enforcement. Exercise allowance fallback, rejected transfers, mixed decimals, rounding and deadline boundaries, and confirm input custody covers aggregate outstanding credit. Check whether integrations read public `credit` during token callbacks. (`MiniVaultSwap.sol` L37, L50–65, L74–113)
