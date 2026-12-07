# Solidity Security Review

## Executive summary

**Block production release.** The supplied source shows caller-scoped accounting and exact settlement checks. Release still requires a reproducible build, target-chain compatibility, and evidence that the configured tokens and oracle uphold the contract’s assumptions. This review covers the supplied source, tests, and three build inputs. No revision ID, deployment manifest, resolved dependency source, or execution results were supplied.

## Observed controls

- **Custody and settlement — satisfied in source.** All four mutating entry points use `nonReentrant`. Deposits credit the caller after an exact vault receipt. Withdrawals and swaps debit only the caller’s credit, then require exact vault outflow and caller receipt. Tests assert rollback for short deposits, withdrawals, and swap payouts, plus successful same-transaction sequential deposits and withdrawal after a reverted payout. (`MiniVaultSwap.sol:50–114`, `test/MiniVaultSwap.t.sol:57–107`)
- **Permit fallback and user bounds — satisfied in source.** Permit binds the configured input token, caller, vault, amount, and deadline. A reverted permit requires sufficient existing allowance, and the transfer remains outside the catch. Swaps enforce expiry, timestamp validity and freshness, and a positive minimum output with `mulDiv` pricing. Tests assert the unavailable-permit fallback, stale-quote rejection, minimum-output rejection, and successful settlement. (`MiniVaultSwap.sol:10–13, 50–85`, `test/MiniVaultSwap.t.sol:51–55, 109–126`)

## Open release gates and verification

1. **Build and chain compatibility — unverified.** Foundry pins Solidity 0.8.24 and Cancun. The manifest and lockfile pin OpenZeppelin 5.2.0, with a tarball and integrity value recorded. Request clean `npm ci` and `npm test` logs, the effective build profile, resolved import review, and creation/runtime bytecode inspection. Confirm EIP-1153 and compatibility with any other emitted opcodes on each target at launch, then smoke-test deployment and all four entry points there. (`foundry.toml:1–8`, `package.json:4–8`, `package-lock.json:8–16`, `MiniVaultSwap.sol:4–8, 17`)
2. **Oracle and asset suitability — unverified.** Construction checks code presence and basic parameters. Freshness cannot establish price integrity, and per-transfer checks cannot protect backing between calls from rebases or token controls. Request production addresses, oracle source and update authority, price normalization and deviation policy, and token implementation and admin review. Confirm output funding and the intended disposition of input retained after swaps, since the supplied withdrawal path is credit-limited. (`MiniVaultSwap.sol:33–48, 68–114`, `test/MiniVaultSwap.t.sol:24–49`)
3. **Regression results — unverified.** Request passing tests for real permit success, replay and insufficient allowance, nested callback rejection, multi-user custody covering aggregate credit, and settlement boundaries for quote age, expiry, mixed decimals, dust, and insufficient output reserves. (`MiniVaultSwap.sol:54–114`, `test/MiniVaultSwap.t.sol:51–126`)
