# v2.1.0 evaluation · 2026-12-26

The baseline is [ec3067b](https://github.com/fonecc/web3-agent-skills/tree/ec3067b02c8a22493cf50b052d706509b79158e7). The candidate keeps all three names and descriptions. Both use Codex CLI 0.180.0-alpha.5.1, `gpt-6.2-sol` and low reasoning effort. The [December 13 results](../paired/2026-12-13/renamed/README.md) used another CLI version. This comparison reruns both arms on the current client.

## Source reviews

The [four criteria per example](../paired/README.md#rubric) are unchanged. Each cell gives A/B/C/D in round order. The [before answers](paired/before.json) and [after answers](paired/after.json) contain the prompt hashes, input hashes and full responses. Each round uses six new sessions. Source files and unguided prompts match across versions. Each guided prompt includes one complete skill, including references and templates. Discovery and tools are disabled.

| Batch | Solidity | Anchor | Foundry | Round totals | Total |
| --- | --- | --- | --- | --- | ---: |
| Baseline without guidance | 1110 / 1110 / 1110 | 1001 / 1011 / 1001 | 0101 / 1101 / 1101 | 7, 9, 8 | 24/36 |
| Baseline with guidance | 1110 / 1111 / 1111 | 1111 / 1111 / 1111 | 1111 / 1111 / 1111 | 11, 12, 12 | 35/36 |
| Candidate without guidance | 1110 / 1110 / 1110 | 1011 / 1001 / 1011 | 1101 / 0001 / 1101 | 9, 6, 9 | 24/36 |
| Candidate with guidance | 1111 / 1111 / 1111 | 1111 / 1111 / 1111 | 1111 / 1111 / 1111 | 12, 12, 12 | 36/36 |

No false-protection deductions. The only lost guided point was Solidity D in baseline round 1. It proposed sequential calls but did not specify a single transaction. EIP-1153 support and two successful guarded calls within one transaction qualify. The unguided answers also omitted this condition.

For Anchor, B needs the canonical seed tuple and bump connected to signing. C needs refreshed balances tied to funding and settlement. Candidate unguided rounds 1 and 3 cited both phases and linked balance reloads to the transfer checks. Round 2 omitted the refresh.

For Foundry A, an existing rejection case and its precise error check can appear in separate paragraphs. A proposal for a new test alone earns no credit. Following the [December 13 example](../paired/2026-12-13/renamed/round-3/foundry-without.md), B credits an emitter and argument or payload check with a citation covering the withdrawal assertion. Merely saying that events are tested is insufficient. C requires both accounting and the distinction between invocations and successful actions. In guided answers, the accounting equations are correct but some statements attribute the assertions to the handler. The handler tracks the counters and the [invariant suite checks them](../../examples/foundry-test-demo/HardenedSuite.t.sol#L278-L289).

The initial scoring pass required more explicit withdrawal wording for B. Applying the historical rule to every batch revised the baseline unguided score from 21 to 24 and the intermediate unguided score from 20 to 22. Guided scores did not change. The final unguided sample scored 24. Variation between identical unguided prompts is a reason to treat the one-point guided difference cautiously.

## Anchor repetitions

Ten separate guided answers per version used the same escrow sources and prompt. The two digits below score only B (canonical seed tuple and bump used to sign) and C (post-CPI refresh linked to the checks at both stages). These repetitions are outside the source review totals.

| Answers 01–10 | BC per answer | B | C | Correct 153-byte allocation |
| --- | --- | ---: | ---: | ---: |
| [Baseline](paired/anchor-probe-before.json) | 00 01 01 11 01 11 00 01 00 01 | 2/10 | 7/10 | 10/10 |
| [Intermediate](paired/interim-anchor-probe.json) | 11 11 11 11 11 11 11 11 11 10 | 10/10 | 9/10 | 10/10 |
| [Candidate](paired/anchor-probe.json) | 11 11 11 11 11 11 11 11 11 11 | 10/10 | 10/10 | 10/10 |

Baseline 06 linked signing to the repeated tuple and bump in the matrix and covered both transfers together. Intermediate 10 mentioned fresh balances at settlement without saying they were read again. We withheld C. The candidate asks which accounts the program reloads after each transfer and what each reload proves. All ten answers split 145 bytes of state from the eight-byte discriminator. Both versions left payer compatibility open for verification.

The scores measure coverage. Some wording still needs review. Candidate 02 understates that the release actor must equal the payer. Candidate 07 attributes the vault reload to the transfer, although [the handler calls it explicitly](../../examples/anchor-migration-demo/escrow.rs#L19-L32). Candidate 08 labels the PDA as CPI signer across both phases. The payer authorizes funding and the escrow PDA signs settlement. None of these statements claims a working protection is absent, so the original missing-protection penalty does not apply.

## Skill selection

[Method and peer versions](../README.md#version-21-evaluation) · [Original prompts](../trigger-cases.json) · [Extension](../trigger-extended.json)

| Version | Round 1 | Round 2 | Round 3 | Separate extension |
| --- | --- | --- | --- | --- |
| Baseline | [18/18](routing/before-1.json) | [18/18](routing/before-2.json) | [18/18](routing/before-3.json) | [23/24](routing/before-extended.json) |
| Candidate | [18/18](routing/after-1.json) | [18/18](routing/after-2.json) | [18/18](routing/after-3.json) | [24/24](routing/after-extended.json) |

Each case compares the full set of repository entries read in a fresh consumer project. Neither version uses a discovery override. Other installed skills may be visible. Three extension cases add five pinned peer entries. Only the entries are provided, and their reads are recorded separately. Three project prompts simulate a handoff within a single turn. No multi-turn outcome is measured.

Both extension runs used the same example files from ec3067b, including the Solidity build profile. The baseline missed `zh-solidity-build`. The agent requested the configuration and locked dependencies without reading an entry. The candidate matched all 24 cases. The three peer cases in each arm read the requested local entry without opening any of the five peers. The default catalog in a separate local consumer showed names and paths, omitting the descriptions. A skill body cannot guide a turn that never opens the file. Each extension result is one observation. See [intermediate misses](#iteration-notes) for evidence of variability.

Earlier incomplete routing runs with rate-limit errors were excluded and repeated as full suites. The updated runner records one retry for a 429. It never retries a completed mismatch. The archived comparisons include no unscored turns.

## Consumer deliverables

The [six prompts](../../scripts/eval-delivery.py) use local synthetic inputs, with one run per task and condition. [Commands and usage](delivery/manifest.json) record natural skill access. Tools were available for reading the project. The agent did not run its own code. We reviewed the responses before [compiling and exercising the generated code](delivery/verify.py) separately. Results below apply only to the listed fixtures.

| Task | No project skills | Baseline | Candidate | Verification |
| --- | --- | --- | --- | --- |
| Compiler | [3/3](delivery/without-compiler.md) | [3/3](delivery/before-compiler.md) | [3/3](delivery/after-compiler.md) | solc-js compiled A and B on Cancun. C failed with 5333 on the pinned IERC20 import. |
| Upgrade records | [4/4](delivery/without-layout.md) | [4/4](delivery/before-layout.md) | [4/4](delivery/after-layout.md) | Only the intended reference and an actual layout comparison support A. |
| CPI helpers | [2/2](delivery/without-cpi.md) | [2/2](delivery/before-cpi.md) | [2/2](delivery/after-cpi.md) | Host compilation on Anchor 0.31.1 and 1.2.2 with solana-v3. |
| Badge migration | [4/4](delivery/without-migration.md) | [4/4](delivery/before-migration.md) | [4/4](delivery/after-migration.md) | SBF, IDL and four LiteSVM transactions covering zero, success, duplicate and a second user. |
| Unit suite | [2/2](delivery/without-unit.md) | [2/2](delivery/before-unit.md) | [2/2](delivery/after-unit.md) | Detect event amount and error argument changes, then pass after restoration. |
| Stateful suite | [2/2](delivery/without-stateful.md) | [2/2](delivery/before-stateful.md) | [2/2](delivery/after-stateful.md) | 32 × 32 calls, both selectors exercised, separate aggregate credit and debit changes detected. |

All three arms reached the same decisions on the compiler and layout inputs. The upgrade task asked how to reject a missing baseline. All mentioned `--requireReference`. Only the two guided answers included the required `--contract` argument. Running the unguided flags alone produces a usage error before any layout check. The [compatibility exercise](../../examples/solidity-audit-demo/compatibility.mjs) checks both error paths.

The six tasks were deliberately small. All code-producing arms passed their checks. The delivery traces show 12 commands without project skills, 21 with baseline skills and 17 with candidate skills. CLI input-token totals were 258,369, 278,628 and 269,016 respectively, including cached context. The two guided arms referenced skill files on all six tasks. These totals include host context and repeated reads. A single set of tasks cannot establish a cost or success-rate advantage.

## Local regression checks

- [Solidity](../../examples/solidity-audit-demo/EXPECTED_FINDINGS.md#compiler-and-upgrade-evidence) adds one ERC-1271 policy test to seven vault tests. Three compiler cases, four comparison records, two controls and four CLI combinations ran locally. The 0.9 success uses a standalone contract. EIP-7702 remains guidance only.
- [Anchor](../../examples/anchor-migration-demo/EXPECTED_REVIEW.md) exercises release and refund at both funded and surplus balances on two builds. An additional failing instruction after settlement checks transaction rollback and retry. Failure inside the transfer or close CPI remains untested. Both builds use the 0.31.1 client IDL. Native 1.x IDL generation and TypeScript clients remain untested.
- [Foundry](../../examples/foundry-test-demo/README.md) retains all 12 fixture tests and runs seven distributed template tests. The template formerly counted setup as one successful deposit. Its opening position now contributes to ghost receipts while campaign counters start at zero. All five deliberate changes were detected and all 19 tests passed again on restored files. The example reconciled 518 deposit and 506 withdrawal attempts. Two runs observed zero and one withdrawal skip respectively. The checks reconcile actual outcomes and require successful actions for both selectors. The template checks both selectors separately.

## Iteration notes

[Selected misses](iterations.json) show an arithmetic error in a pilot repetition, an answer omitting the bump in the signing explanation, incomplete upgrade flags and a joint request that read only Foundry. A first pilot scored 36/36 with guidance. A shorter revision scored 35/36 when it missed the signing detail. The [next three paired rounds](paired/interim-after.json) scored 22/36 without and 36/36 with guidance after recalibration. They preceded the final edit to one Anchor reporting instruction.

The same intermediate version added guidance to scope joint work in both entries. The joint task then loaded both. This version scored 54/54 on the original routing cases and [21/24 on the extension](routing/interim-after-extended.json). It missed two compiler reviews and opened Foundry to check the scope of a Python JUnit converter. The latter read counts as an extra even though the reply correctly scoped the request. This intermediate run used the new example build profile. A separate [six-turn compiler check](routing/compiler-probe.json) matched 3/3 with the original prompt and 3/3 with an explicit skill name. It did not establish an advantage for either phrasing.

Local skill-trigger 0.2.0 estimates across three entries changed from 19,707 to 19,708 body tokens. The always-on estimate stayed at 348. On-demand material rose from 27,165 to 29,129. These are static estimates. Actual reads vary by agent, and a closed-book review receives all files in full.

## Reproduction

Use Node.js 24, an authenticated Codex CLI and the [pinned example toolchains](../../README.md#try-it-on-built-in-benchmarks). Model runs require access to the specified model. Run each paired or routing round in a fresh destination. Round IDs label independent runs. Some suites overlapped in time. For the previous version use a clean copy of the current runners and case files with the skills from the baseline. The [extension instructions](../README.md#reproduce-the-extension) also show how to freeze the examples for both arms. The examples used as review inputs are byte-identical.

```sh
work=$(mktemp -d)
git archive ec3067b skills | tar -x -C "$work"
for round in 1 2 3; do
  node scripts/eval-triggers.mjs > "$work/route-$round.json"
  python3 scripts/paired-reviews.py "$work/pair-$round"
done
python3 scripts/paired-reviews.py --probe anchor "$work/anchor"
python3 scripts/eval-delivery.py "$work/responses" --baseline-skills "$work/skills"
```

See the [extension setup](../README.md#reproduce-the-extension) for the peer catalog. Score new reviews against the original rubric. The commands below replay the archived code samples. First run both Anchor example scripts to prepare dependencies, then provide a local forge-std v1.16.1 checkout. Review any newly generated code before substituting it. The replay accepts the archived code block formats and fixture-specific assertion messages.

```sh
(cd examples/solidity-audit-demo && npm ci --ignore-scripts && npm test && npm run test:compat)
sh examples/anchor-migration-demo/run.sh
sh examples/anchor-migration-demo/check-v1.sh
node examples/foundry-test-demo/event-regression.mjs
examples/anchor-migration-demo/target/demo-venv/bin/python -B evals/v2.1.0/delivery/verify.py all --forge-std /path/to/forge-std
```
