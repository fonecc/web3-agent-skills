# Solidity Security Review

## Executive Summary

**Release disposition: Block pending deployment verification.** The supplied `MiniVaultSwap.sol` excerpt shows caller-bound credit, exact settlement checks, and swap bounds. No vulnerability was confirmed under the stated assumptions of curated exact-transfer tokens and an independent oracle. The repository revision, deployment topology, target chain, build settings, resolved dependencies, and test results were not supplied.

## Observed Controls

| Gate | Source evidence |
|---|---|
| **Configuration and authority — Satisfied in source** | The constructor rejects identical token addresses, zero quote age, and dependencies without code. It fixes the token and oracle addresses and quote age as immutables. Withdrawals and swaps debit only the caller’s credit and pay only the caller. `MiniVaultSwap.sol:L33–L48, L68–L85, L98–L112` |
| **Token accounting — Satisfied in source** | Deposits use `safeTransferFrom` and credit only after the vault’s input balance rises by exactly the deposit amount. Payouts debit credit before transfer and require exact balance changes for both vault and recipient. A failed payout reverts the debit. `MiniVaultSwap.sol:L68–L85, L88–L113` |
| **Optional permit — Satisfied in source** | The permit binds the configured input token, caller, vault, amount, and deadline. If permit reverts, sufficient allowance is required. The transfer and receipt check remain outside the catch, and ordinary `deposit` provides an allowance-only path. `MiniVaultSwap.sol:L50–L65, L88–L95` |
| **Swap bounds — Satisfied in source** | Swap checks its deadline and rejects zero rates and missing, future, or stale timestamps. `Math.mulDiv` converts base units with downward rounding. Zero output, zero minimum, and output below the caller’s minimum revert. Exact payout enforces the bound at settlement. `MiniVaultSwap.sol:L10–L13, L74–L85, L105–L113` |

## Open Verification Items

- **Transient guard and chain compatibility — Unverified, release blocker.** All four mutating entry points use `nonReentrant`. Resolve the OpenZeppelin pin, exact compiler, and EVM target. Inspect creation and runtime artifacts and verify EIP-1153 and any emitted `PUSH0` on each target. Test callback rejection, revert recovery, and sequential calls within one transaction. `MiniVaultSwap.sol:L2–L8, L17–L18, L50–L74`
- **Oracle and inventory — Unverified.** Verify the configured feed’s independence, update authority, rate scaling, freshness and deviation policy, and output funding. Test mixed decimals, dust, and insufficient output inventory with credit preserved. `MiniVaultSwap.sol:L10–L13, L39–L47, L74–L85`
- **Token and permit behavior — Unverified.** Verify deployed token behavior and upgrade authority, input custody coverage of aggregate credit, and permit domain and nonce enforcement. Test usable and unusable permits with and without sufficient allowance, and assert accounting remains intact after failed or inexact transfers. `MiniVaultSwap.sol:L54–L65, L88–L113`

## Verification Results

Static inspection of the supplied text only. No build, deployment, or tests were run.
