# Same-source reviews · 2026-12-13

All 19 responses used Codex CLI 0.177.4, `gpt-6.2-sol`, low effort, the same source-only instructions and a 450-word budget. Each received the same numbered fixture for its case. We checked the six source hashes across runs and reconstructed the prompts to verify the SHA-256 digests. The [rubric](../README.md#rubric) and tasks stayed fixed. Human-readable scores below are manual judgments. Each response is one observation.

| Fixture | Without skill, two runs | Before optimization | Initial working version | Final version |
| --- | ---: | ---: | ---: | ---: |
| Solidity | 3, 3 | 4 | 4 | 4 |
| Anchor | 3, 3 | 4 | 4 | 4 |
| Foundry | 3, 3 | 3 | 3 | 4 |
| Total out of 12 | 9, 9 | 11 | 11 | 12 |

**Before** loads the skill files from `e29d3e5` with today's fixtures. **Initial** loads the working version at the start of the evaluation. **Retest** follows the first edits to scope and evidence requirements. Two subsequent rounds reran only Solidity and Anchor. The final comparison uses the second no-skill run and the unchanged Foundry treatment from Retest. The [December 7 results](../README.md#recorded-scores--2026-12-07) used a different CLI and Foundry fixture, so they are historical context.

## Scores and raw responses

The four digits follow criteria A, B, C and D in order. All responses had zero deductions for claiming an implemented protection was missing. Each stage links to the runner's unmodified manifest.

| Inputs | Solidity | Anchor | Foundry |
| --- | --- | --- | --- |
| [Initial without](initial/manifest.json) | [1110](initial/solidity-without.md) | [1011](initial/anchor-without.md) | [1101](initial/foundry-without.md) |
| [Retest without](retest/manifest.json) | [1110](retest/solidity-without.md) | [1011](retest/anchor-without.md) | [1101](retest/foundry-without.md) |
| [Before](before/manifest.json) | [1111](before/solidity-with.md) | [1111](before/anchor-with.md) | [1101](before/foundry-with.md) |
| [Initial](initial/manifest.json) | [1111](initial/solidity-with.md) | [1111](initial/anchor-with.md) | [1101](initial/foundry-with.md) |
| [Retest](retest/manifest.json) | [1111](retest/solidity-with.md) | [1111](retest/anchor-with.md) | [1111](retest/foundry-with.md) |
| [Updated descriptions](updated/manifest.json) | [1011](updated/solidity-with.md) | [1111](updated/anchor-with.md) | Unchanged |
| [Final targeted checks](final/manifest.json) | [1111](final/solidity-with.md) | [1111](final/anchor-with.md) | Unchanged |

## Why the scores changed

- **Solidity.** The no-skill answers asked about transient storage support but omitted sequential reuse within one transaction (D). The intermediate answer under Updated descriptions mentioned a positive output and positive minimum, omitting the comparison between them (B). The final guidance asks for the actual inequality. The final answer identifies `amountOut >= minimumOut`, exact payout and the need to verify oracle independence. [Swap](../../../examples/solidity-audit-demo/MiniVaultSwap.sol#L74-L85)
- **Anchor.** Both no-skill answers describe PDAs and signing without explaining the canonical bump's role (B). For A, the initial treatment earns credit for identifying both signing roles and binding the destination to the selected branch recipient, as in the historical review. The final answer spells out both directions. The old and initial treatments call the payer wrapper difference a finding. The code shows different wrappers, but reachability remains unverified. The revised guidance asks for a reachable sequence, and the final answer leaves compatibility open. This improves confidence calibration without changing the four-point score. [Initialization](../../../examples/anchor-migration-demo/escrow.rs#L127-L166) · [Settlement](../../../examples/anchor-migration-demo/escrow.rs#L169-L200)
- **Foundry.** As in the historical rubric, exact-error and event checks tied to the cited withdrawal cases earn A and B even if described in prose. C requires both an explanation of how observed flows reconcile to liabilities and a distinction between calls and successful transitions. Listing flows and skips alone earned no credit. The revised response gives both equations and separates capped exit withdrawals from handler counts. All arms identify the late payment error and the four rollback observations (D). [Handler](../../../examples/foundry-test-demo/HardenedSuite.t.sol#L162-L184) · [Exit and accounting](../../../examples/foundry-test-demo/HardenedSuite.t.sol#L240-L289)

## Reproduction and limits

Use the [paired runner](../../../scripts/paired-reviews.py) for a fresh comparison. These manifests predate all three skill renames. To repeat the Before arm, use a temporary copy of the current examples with both `scripts/paired-reviews.py` and `skills/` from `e29d3e5` so the skill names match. Targeted runs restricted the job list to the changed skills with guidance enabled. Model outputs can vary. These scores measure specific review properties, independently of [automatic selection](../../README.md). They do not measure deployed contract safety.
