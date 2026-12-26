# MiniVaultSwap Review Exercise

## 30-second walkthrough

In two fresh chats, run the same prompt against [MiniVaultSwap.sol](MiniVaultSwap.sol). Enable [Solidity Contract Security Audit](../../skills/solidity-contract-security-audit/SKILL.md) only in the second chat. Keep this answer key out of both prompts.

> Audit MiniVaultSwap.sol. Identify the four boundaries that protect approvals, valuation, token custody, and transaction-local locking. Cite the relevant functions, explain the impact of losing each control, and state the evidence still needed for release.

Score one point per row when the response names the control, cites its implementation, and states a defensive verification property. The source is the hardened reference. Treat the severities below as ratings for the described missing controls under the stated assumptions.

| ID | Missing control and impact | Severity | Hardened reference and acceptance condition |
| --- | --- | --- | --- |
| SV-01 | Mandatory successful permit can deny an otherwise authorized deposit when the supplied permit has already been consumed. | Medium | [Caller-bound permit and allowance fallback](MiniVaultSwap.sol#L54-L66). A valid local allowance suffices when permit is unavailable. Insufficient allowance preserves balances and credit. |
| SV-02 | A manipulable spot price used as settlement input can misprice payouts and put reserves at risk. | High | [Independent quote, freshness, deadline, and minimum output](MiniVaultSwap.sol#L74-L85). Invalid or stale quotes and unmet user bounds preserve credit. Production review must establish the configured oracle's independence and units. |
| SV-03 | Crediting the nominal transfer request can create liabilities above custody for a fee-on-transfer input token. | High | [Observed exact receipt](MiniVaultSwap.sol#L88-L96) and [observed payout](MiniVaultSwap.sol#L105-L113). A short receipt in a synthetic fixture reverts before credit, and deposit credit equals the increase in vault custody. The deposit implementation does not measure the payer debit. Payout checks both vault debit and recipient receipt. |
| SV-04 | A transient lock left active after success can block later valid operations in a batch. A missing guard on a shared boundary can also leave inconsistent state observable. | Medium | [Shared OpenZeppelin guard](MiniVaultSwap.sol#L50-L85). The inherited guard clears on success and uses EIP-1153 isolation. Two independent valid sequential calls in a local Cancun transaction remain usable. |

## Build assumptions

The fixture compiles with Solidity 0.8.24, a Cancun EVM target, and OpenZeppelin Contracts v5.2.0. It assumes configured exact-transfer tokens, pre-funded output inventory, and a trusted quote adapter with cross-asset base-unit scaling. The live oracle and token policies require separate evidence.

From the checkout root run `(cd examples/solidity-audit-demo && npm ci --ignore-scripts && npm test && npm run test:compat)` with Node.js 24 and Forge. The seven MiniVaultSwap tests use a configurable quote and fixture tokens. The permit case exercises the allowance fallback with a token lacking Permit. A separate [ERC-1271 wallet fixture](test/WalletPolicy.t.sol) checks how OpenZeppelin responds to a change in preapproval. It does not add wallet signature handling to the vault. Oracle independence, signed-permit interoperability and delegated accounts require separate integration evidence.

## Compiler and upgrade evidence

[The compatibility exercise](compatibility.mjs) builds synthetic contracts with solc-js 0.8.24 and 0.9.0. The pinned OZ 5.2.0 `IERC20` compiles on 0.8.24. A standalone ledger compiles on 0.9.0, where importing the same interface fails with compiler error 5333 at the interface's `^0.8.20` pragma. The vault itself remains pinned to 0.8.24.

The exercise also uses OpenZeppelin Upgrades Core 1.48.0 with a local build representing a known deployment. All four runs below return success. Only one validates the intended layout.

| Reference selection | Comparison reported | Intended layout |
| --- | --- | --- |
| Ledger → LedgerV2 | New field appended, existing slot preserved | Compatible |
| No reference | Standalone checks only | Unverified |
| Other → LedgerV2 | Layout fits, but Other is unrelated to the declared deployment | Unverified |
| Ledger with layout check skipped | Standalone checks only | Unverified |

Two controls confirm that requiring a reference rejects omission and changing the original field's type fails the layout check. The CLI check runs `validate <build-info-dir> --contract Ledger.sol:LedgerV2 --reference Ledger.sol:Ledger --requireReference`. Omitting the baseline triggers the required-reference error. Omitting the candidate causes an argument error before any comparison. The exercise makes no deployment or runtime upgrade claim.

## Rounding regression

The [dust test](test/MiniVaultSwap.t.sol#L114-L129) sets a rate of `5e17` and a minimum output of one. Input one returns `MinimumOutput(0, 1)` with unchanged credit and balances. The same credit then buys one output unit for two input units. This checks the observable result. Both zero output and output below the minimum lead to the same error.

To check test sensitivity, use a temporary copy and change only the quote calculation in `swap` to `Math.mulDiv(amountIn, rate, 1e18, Math.Rounding.Ceil)`. Run the same tests against both copies. The six older tests pass in both. Only the dust test fails on the rounded-up copy with `expected dust rejection`. This is a simulated regression. A real fix review still needs the reported base and patch revisions.

## Worked PR impact review

For a PR touching the payout helper or oracle wiring, record the actual base and head revisions and trace these paths.

| Change | Reachable caller and property | Configuration origin | Regression evidence |
| --- | --- | --- | --- |
| [`_payExact`](MiniVaultSwap.sol#L105-L113) | [`withdraw`](MiniVaultSwap.sol#L68-L72) pays the input token. A short payout must roll back the credit debit and both balances. | Constructor argument `input_` selects the asset. | `test_Withdraw_ShortPayoutRollsBackThenExactPayoutSucceeds` checks rollback and a later exact payout. |
| [`_payExact`](MiniVaultSwap.sol#L105-L113) | [`swap`](MiniVaultSwap.sol#L74-L85) pays the output token. Passing the quote check still requires exact delivery. | Constructor argument `output_` selects the asset. | `test_Swap_ShortOutputRollsBackCreditAndPayout` checks output balances and input credit. |
| [`oracle_` and `quoteAge_`](MiniVaultSwap.sol#L39-L47) | `swap → rateAndTimestamp` must reject stale observations and output below the user minimum. | [Test setup](test/MiniVaultSwap.t.sol#L47-L54) deploys `LocalQuote` and supplies its address and 60 seconds. Production adapter address, feed source and age policy are unverified. | `test_QuoteFreshnessAndMinimumOutput_GateSettlement` checks local settlement bounds. Request the target network deployment artifact and adapter configuration to assess price integrity. |
