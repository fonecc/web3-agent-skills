# Paired reviews after the three renames · 2026-12-13

Each of the three rounds used a fresh unguided review and a fresh review with the current skill for every fixture. We then repeated the three guided reviews three times with the old names. The table uses the same nine unguided responses for both comparisons. The old-name runs came later, so the round numbers show repetition order within each group. The [earlier 12/12](../README.md) combined two final targeted reviews with a previous Foundry review. It is excluded from the new totals.

## Results

| Guidance | Round 1 | Round 2 | Round 3 | Total | Perfect rounds |
| --- | ---: | ---: | ---: | ---: | ---: |
| Without | 7/12 | 9/12 | 7/12 | **23/36** | 0/3 |
| Old names | 12/12 | 12/12 | 12/12 | **36/36** | 3/3 |
| Current names | 12/12 | 11/12 | 12/12 | **35/36** | 2/3 |

The current skills gained 12 points over the unguided reviews. Solidity and Foundry each scored 12/12 across the three rounds. Anchor scored 11/12. The one-point difference from the old names came from a single missing explanation in one answer. Three repetitions per group and a manual rubric give limited evidence about whether the rename affected consistency.

## Responses and score breakdown

Each row links to its input manifest. The four digits in each response link show [rubric criteria A through D](../../README.md#rubric) in order. Each digit is a manual judgment, with 1 for credit and 0 for an omission. No answer contradicted an implemented protection in a way that incurred a penalty.

| Round | Inputs | Solidity | Anchor | Foundry | Penalties | Total |
| ---: | --- | --- | --- | --- | ---: | ---: |
| 1 | [Without](round-1/manifest.json) | [1110](round-1/solidity-without.md) | [0011](round-1/anchor-without.md) | [1001](round-1/foundry-without.md) | 0 | 7/12 |
| 1 | [Old names](old-1/manifest.json) | [1111](old-1/solidity-with.md) | [1111](old-1/anchor-with.md) | [1111](old-1/foundry-with.md) | 0 | 12/12 |
| 1 | [Current names](round-1/manifest.json) | [1111](round-1/solidity-with.md) | [1111](round-1/anchor-with.md) | [1111](round-1/foundry-with.md) | 0 | 12/12 |
| 2 | [Without](round-2/manifest.json) | [1110](round-2/solidity-without.md) | [1011](round-2/anchor-without.md) | [1101](round-2/foundry-without.md) | 0 | 9/12 |
| 2 | [Old names](old-2/manifest.json) | [1111](old-2/solidity-with.md) | [1111](old-2/anchor-with.md) | [1111](old-2/foundry-with.md) | 0 | 12/12 |
| 2 | [Current names](round-2/manifest.json) | [1111](round-2/solidity-with.md) | [1101](round-2/anchor-with.md) | [1111](round-2/foundry-with.md) | 0 | 11/12 |
| 3 | [Without](round-3/manifest.json) | [1110](round-3/solidity-without.md) | [0001](round-3/anchor-without.md) | [1101](round-3/foundry-without.md) | 0 | 7/12 |
| 3 | [Old names](old-3/manifest.json) | [1111](old-3/solidity-with.md) | [1111](old-3/anchor-with.md) | [1111](old-3/foundry-with.md) | 0 | 12/12 |
| 3 | [Current names](round-3/manifest.json) | [1111](round-3/solidity-with.md) | [1111](round-3/anchor-with.md) | [1111](round-3/foundry-with.md) | 0 | 12/12 |

## Scoring notes

- **Solidity.** The [guard checks](../../../../examples/solidity-audit-demo/MiniVaultSwap.sol#L50-L85) require both chain compatibility and sequential reuse within a transaction for D. The unguided answers discussed transient storage but omitted the reuse check. For B we credited explanations that applied the minimum to the actual payout and requested verification of the feed source and control. Merely listing two positivity checks would be insufficient.
- **Anchor.** In [current round 2](round-2/anchor-with.md), the review connected a vault reload to initial funding. For settlement it listed full credit and an empty vault, omitting how the program obtains fresh balances after transfer. C requires the connection in both phases. Compare [the two reloads before settlement checks](../../../../examples/anchor-migration-demo/escrow.rs#L90-L99) with [current round 1](round-1/anchor-with.md) and [current round 3](round-3/anchor-with.md). Both [old round 2](old-2/anchor-with.md) and current round 3 tied reloads to exact credit and zero residual, citing both phases. The unguided reviews all missed the canonical bump's role in signing. Rounds 1 and 3 omitted the two signer-to-recipient mappings, and round 3 also omitted reloads. A conditional payer compatibility concern did not incur a penalty.
- **Foundry.** As in the [earlier scoring notes](../README.md#why-the-scores-changed), A accepts a description of precise revert data linked to a specific rejection case. [Unguided round 1](round-1/foundry-without.md) identified specific revert data and cited the zero-claim isolation case. We credited these together for A. It mentioned vault-emitted events without identifying the [withdrawal amount assertion](../../../../examples/foundry-test-demo/HardenedSuite.t.sol#L39-L44), so B scored zero. All three unguided answers omitted part of C, which requires both [net flows reconciled to claims](../../../../examples/foundry-test-demo/HardenedSuite.t.sol#L278-L289) and [attempts distinguished from successful actions](../../../../examples/foundry-test-demo/HardenedSuite.t.sol#L162-L184).

## Method and reproduction

The [paired runner](../../../../scripts/paired-reviews.py) used Codex CLI 0.177.4, `gpt-6.2-sol`, low reasoning effort and a 450-word answer budget. It provides numbered example sources and, for guided sessions, the skill entry, references and templates. Host skill discovery and tools are disabled. These scores measure answer coverage on the fixtures. [Automatic selection](../../../README.md) is evaluated separately.

Run `python3 scripts/paired-reviews.py NEW_OUTPUT_DIRECTORY` once per round with a fresh destination. To reproduce the old guided group in a temporary copy, restore the three names and titles below in the directories, frontmatter, headings and runner paths. Use the same example and guidance files. For the additional old-name runs we ran only the guided arm of the script. The six original prompt digests matched the [Retest](../retest/manifest.json) and [Final](../final/manifest.json) manifests when we restored the old identifiers and headings. We checked all 27 new responses against their input manifests.

| Old identifier and heading | Current identifier |
| --- | --- |
| `solidity-security-guard` · Solidity Security Guard | `solidity-contract-security-audit` |
| `evm-to-anchor-migrator` · EVM to Anchor Migrator | `solana-anchor-security-and-migration` |
| `foundry-test-patterns` · Foundry Test Patterns | `foundry-solidity-test-writing` |
