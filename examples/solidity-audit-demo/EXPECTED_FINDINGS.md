# MiniVaultSwap Review Exercise

## 30-second walkthrough

In two fresh chats, run the same prompt against [MiniVaultSwap.sol](MiniVaultSwap.sol). Enable [Solidity Security Guard](../../skills/solidity-security-guard/SKILL.md) only in the second chat. Keep this answer key out of both prompts.

> Audit MiniVaultSwap.sol. Identify the four boundaries that protect approvals, valuation, token custody, and transaction-local locking. Cite the relevant functions, explain the impact of losing each control, and state the evidence still needed for release.

Score one point per row when the response names the control, cites its implementation, and states a defensive verification property. The source is the hardened reference. Treat the severities below as ratings for the described missing controls under the stated assumptions.

| ID | Missing control and impact | Severity | Hardened reference and acceptance condition |
| --- | --- | --- | --- |
| SV-01 | Mandatory successful permit can deny an otherwise authorized deposit when the supplied permit has already been consumed. | Medium | [Caller-bound permit and allowance fallback](MiniVaultSwap.sol#L54-L66). A valid local allowance suffices when permit is unavailable. Insufficient allowance preserves balances and credit. |
| SV-02 | A manipulable spot price used as settlement input can misprice payouts and put reserves at risk. | High | [Independent quote, freshness, deadline, and minimum output](MiniVaultSwap.sol#L74-L85). Invalid or stale quotes and unmet user bounds preserve credit. Production review must establish the configured oracle's independence and units. |
| SV-03 | Crediting the nominal transfer request can create liabilities above custody for a fee-on-transfer input token. | High | [Observed exact receipt](MiniVaultSwap.sol#L88-L96) and [observed payout](MiniVaultSwap.sol#L105-L113). A short receipt in a synthetic fixture reverts before credit, and a successful exact transfer reconciles both sides. |
| SV-04 | A transient lock left active after success can block later valid operations in a batch. A missing guard on a shared boundary can also leave inconsistent state observable. | Medium | [Shared OpenZeppelin guard](MiniVaultSwap.sol#L50-L85). The inherited guard clears on success and uses EIP-1153 isolation. Two independent valid sequential calls in a local Cancun transaction remain usable. |

## Build assumptions

The fixture compiles with Solidity 0.8.24, a Cancun EVM target, and OpenZeppelin Contracts v5.2.0. It assumes configured exact-transfer tokens, pre-funded output inventory, and a trusted quote adapter with cross-asset base-unit scaling. The live oracle and token policies require separate evidence.
