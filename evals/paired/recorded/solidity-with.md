# Solidity Security Review

## Executive Summary

**Block production release pending verification of chain compatibility, oracle integrity, and token behavior.** No vulnerability was confirmed in the supplied `MiniVaultSwap.sol` excerpt. The review covered deposit, permit deposit, withdrawal, and swap by static inspection. The source uses constructor-set immutable dependencies and shows no application-level admin or upgrade entry point. The deployed architecture and dependency versions are unverified. (`MiniVaultSwap.sol:L16–18, L33–86`)

## Observed controls

| Control | Source evidence |
|---|---|
| **Configuration** | The constructor requires distinct token addresses, deployed code at both token addresses and the oracle address, and a positive `maxQuoteAge`. The dependency addresses and quote age are immutable. (`L33–48`) |
| **Permit and caller authority** | `depositWithPermit` checks amount and deadline, then requests an allowance for the configured input token with `msg.sender` as owner and the vault as spender. If permit reverts, the caller must already have sufficient allowance. The transfer and credit checks run outside the catch. Plain `deposit` provides an allowance-only route. (`L50–66, L88–95`) |
| **Custody and settlement** | `SafeERC20` wraps transfers. Deposits credit the caller only after an exact increase in the vault’s input balance. Withdrawals and swaps debit only the caller’s available credit before payout. The vault’s loss and the caller’s receipt must both equal the payout, or the operation reverts, rolling back the debit. (`L68–85, L88–113`) |
| **Swap bounds** | The swap enforces a deadline and rejects zero rates and zero, future, or stale timestamps. `Math.mulDiv` applies the `1e18` scale to a rate expressed in base units, rounding down. Output and the caller’s minimum must both be positive, and exact settlement enforces that minimum on receipt. (`L10–13, L74–85, L105–113`) |
| **Reentrancy coverage** | All four state-changing entry points use the inherited `nonReentrant` modifier, covering permit and token calls as well as the swap’s oracle read. (`L8, L17, L50–85`) |

## Open verification items

- **Build and chain.** Obtain the pinned compiler, OpenZeppelin source, build profile, and bytecode. Confirm EIP-1153 and any emitted `PUSH0` or `MCOPY` support on each target. Test callback rejection, rollback, and sequential reuse in one transaction. (`L2–8, L50–85`)
- **Oracle.** Verify feed independence, update authority, manipulation resistance, units, and the configured freshness window. Exercise timestamp, rounding, mixed-decimal, and minimum-output boundaries. (`L10–13, L39–47, L74–85`)
- **Tokens and solvency.** Confirm exact-transfer, non-rebasing behavior and permit domain, nonce, and expiry semantics. Test allowance fallback, failed settlement, including insufficient output inventory, and that input custody covers aggregate outstanding credit. (`L54–65, L68–113`)

Build and runtime checks remain unexecuted.
