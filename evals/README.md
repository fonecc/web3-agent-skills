# Skill routing benchmark

From the checkout root, run the structural validator with Node.js 24. Then run the behavioral evaluation with an authenticated Codex CLI and model access:

```sh
node scripts/validate-skills.mjs
node scripts/eval-triggers.mjs > trigger-results.json
```

The second command makes 18 model calls. It starts one ephemeral read-only session per prompt, in a new empty consumer project containing copies of the three skills. Each agent sees the original prompt, the CLI's skill catalog and a common first-turn scope. The answer key, other cases and example source files are outside its project. User-installed skills may also be available. Only the three skills in this repository count toward the score.

The runner records a load when a completed command returns a skill entry's frontmatter in the Codex JSONL trace. A mention in a reply alone does not count. It compares the set of observed loads to `expectedSkills`. A missing expected load is a false negative. An extra observed load is a false positive. A failed or incomplete model call is unscored. Any mismatch or unscored case gives the runner a nonzero exit status. The CLI version and requested model are recorded with each run. To retain local tool traces for inspection, point `EVAL_TRACE_DIR` at an existing private directory. Traces can contain local paths and installed skill contents.

## Version 2.1 evaluation

The [v2.1 comparison](v2.1.0/README.md) uses the original 18 cases and a separate [24-case extension](trigger-extended.json). The extension covers six Chinese prompts, four combined Solidity and Foundry tasks, four cross-chain scope decisions, four adjacent tasks, three consumer projects and three peer-catalog cases. The consumer cases start with files and a handoff in the prompt. They are single turns.

For an explicit 429 the trigger runner waits 30 seconds and retries only those unscored turns once, serially. Each retry uses a fresh project and records `retryReason`. With trace capture enabled, the first trace is retained next to the `-retry.jsonl` trace. Other errors remain unscored. Completed mismatches are never retried by the runner.

### Reproduce the extension

Run the following from the checkout root. Only the last three cases add the five pinned third-party entry files. The check measures initial selection. It does not run third-party tools or test the peers' supporting files. The same exact-set rule scores this repository's skills. `peerLoads` records additional entries independently.

```sh
peers=$(mktemp -d)
get_entry() {
  mkdir -p "$peers/$1"
  curl -fsSL "https://raw.githubusercontent.com/$2/$3/$4" -o "$peers/$1/SKILL.md"
}
get_entry eth-to-sol solana-foundation/eth-to-sol-skill 14cdea5eecff9dc45b00b240773c08a922667862 SKILL.md
get_entry solana-dev solana-foundation/solana-dev-skill 748762f824beb7bad80d383397b2999301b03899 skills/solana-dev/SKILL.md
for name in develop-secure-contracts setup-solidity-contracts upgrade-solidity-contracts; do
  get_entry "$name" OpenZeppelin/openzeppelin-skills f82d2d95880076cac83b8d3ee1bfe48defec0aff "skills/$name/SKILL.md"
done
node scripts/eval-triggers.mjs --extended "$peers" > trigger-results-extended.json
```

That command uses this checkout's examples. For a comparison with the same project files as the archived v2.1 extension, use the baseline examples in a temporary directory. The Solidity profile now restricts source discovery to avoid compiling Solidity files shipped by the validation dependency.

```sh
frozen=$(mktemp -d)
git archive ec3067b examples skills | tar -x -C "$frozen"
mkdir "$frozen/scripts" "$frozen/evals"
cp scripts/eval-triggers.mjs "$frozen/scripts/"
cp evals/trigger-extended.json "$frozen/evals/"
node "$frozen/scripts/eval-triggers.mjs" --extended "$peers" > "$frozen/before.json"
mv "$frozen/skills" "$frozen/baseline-skills"
cp -R skills "$frozen/skills"
node "$frozen/scripts/eval-triggers.mjs" --extended "$peers" > "$frozen/after.json"
```

### Reproduce the reviews and delivery tasks

Use fresh destinations outside the repository. Run the paired command once per round. Keep the targeted probe separate. These commands require authenticated Codex access. Run one suite at a time to limit concurrent requests.

```sh
runs=$(mktemp -d)
git archive ec3067b skills | tar -x -C "$runs"
python3 scripts/paired-reviews.py --probe anchor "$runs/probe"
python3 scripts/paired-reviews.py "$runs/round-1"
python3 scripts/eval-delivery.py "$runs/delivery" --baseline-skills "$runs/skills"
```

The [review rubric](paired/README.md#rubric) applies only to the source-only reviews. Delivery sessions use normal discovery in isolated consumer directories. The three arms share a task and inputs. Omit `--baseline-skills` for six candidate-only calls. The runner saves proposed code without executing it. Review generated files and commands before any local replay. Command traces can contain local paths. The replay in [the report](v2.1.0/README.md) uses reviewed artifacts only.

## Comparing three Foundry names under default discovery

On 2026-12-13 we renamed `foundry-forge-solidity-test-writing` to `foundry-solidity-test-writing`. Solidity and Anchor kept their names. We verified that the three Foundry variants differed only in directory, frontmatter name and heading. The [18 prompts](trigger-cases.json), guidance, descriptions and exact-set rule stayed fixed. The answer key uses the matching skill identifier.

All runs used Codex CLI 0.177.4, default skill discovery (`discoveryArgs: []`, descriptions omitted), `gpt-6.2-sol` and low reasoning effort. The runner used a fresh read-only project per call, with only one Foundry variant installed. We checked the new results against the completed commands in the local traces.

### Python coverage report conversion

The prompt `foundry-06-python` asks for a Python script that converts a local Forge coverage JSON file to CSV. It should load no repository skill. Before the full runs we repeated this prompt in ten groups of three concurrent sessions. A temporary copy of the runner rotated launch order, selected the corresponding skill directory and recognized all three names for scoring. The arm and repetition suffixes appeared only in the local case IDs.

| Name | [Current comparison](routing-2026-12-13/writing-probe-default.json) | [Earlier comparison](routing-2026-12-13/forge-probe-default.json) |
| --- | ---: | ---: |
| `foundry-solidity-test-authoring` | 8/10 | 9/10 |
| `foundry-forge-solidity-test-writing` | 10/10 | 8/10 |
| `foundry-solidity-test-writing` | 10/10 | No earlier run |

The two extra reads were in the authoring arm. In group 4 the model checked whether the skill applied. In group 9 it looked for coverage report format guidance. The two writing variants tied in the current comparison. The result for the unchanged Forge name varied between samples, so these observations do not isolate a benefit from removing `forge`. Focused trials are excluded from the full-run scores.

### Full benchmark by name

We ran all three rounds for the current name consecutively with the default command above. The other two rows use the earlier full runs for those names.

| Foundry name | Round 1 | Round 2 | Round 3 | Exact sets | Extra reads | Missed | Unscored |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `foundry-solidity-test-authoring` | [18/18](routing-2026-12-13/all-renamed-default-1.json) | [17/18](routing-2026-12-13/all-renamed-default-2.json) | [18/18](routing-2026-12-13/all-renamed-default-3.json) | 53/54 | 1 | 0 | 0 |
| `foundry-forge-solidity-test-writing` | [17/18](routing-2026-12-13/forge-default-1.json) | [18/18](routing-2026-12-13/forge-default-2.json) | [18/18](routing-2026-12-13/forge-default-3.json) | 53/54 | 1 | 0 | 0 |
| `foundry-solidity-test-writing` | [18/18](routing-2026-12-13/writing-default-1.json) | [18/18](routing-2026-12-13/writing-default-2.json) | [18/18](routing-2026-12-13/writing-default-3.json) | **54/54** | **0** | **0** | **0** |

All three current runs exited successfully. The exact matches comprised 15 Solidity-only, 15 Anchor-only, 12 Foundry-only and 12 no-skill cases. The previous two names each produced one extra Foundry read on the Python converter. With the current name that prompt matched in all 10 focused trials and all 3 full rounds. These runs meet the three-round goal for this CLI, model and prompt set. A one-case difference from earlier runs leaves uncertainty about future performance.

The [earlier benchmark with `foundry-test-patterns`](#default-routing-after-the-anchor-rename) scored 48/54. It also used a different Solidity name, so it is a historical reference for the full suite.

## Default routing with the new Foundry name

On 2026-12-13 we changed `foundry-solidity-test-authoring` to `foundry-forge-solidity-test-writing`. The other skill names remained `solidity-contract-security-audit` and `solana-anchor-security-and-migration`. We verified the only changes to skill files were the Foundry directory, frontmatter name and heading. The [18 prompts](trigger-cases.json), descriptions, guidance and scoring stayed fixed. The expected sets use the corresponding Foundry identifier.

All tests used Codex CLI 0.177.4, `gpt-6.2-sol`, low reasoning effort and default discovery (`discoveryArgs: []`, descriptions omitted). We checked recorded loads against the completed commands in each private trace.

### Focused comparison on the Python report converter

We ran [10 pairs of fresh sessions](routing-2026-12-13/forge-probe-default.json) before starting the full rounds. Each pair ran the unchanged `foundry-06-python` prompt concurrently in separate consumer projects, one per name, alternating which started first. A temporary runner copy selected the matching skill directory for each arm and recognized both identifiers for scoring. The `before` and `after` suffixes and pair numbers appear only in the local case IDs. No repository skill was expected.

| Foundry name | Exact matches | Unwanted Foundry reads | Pair numbers with a mismatch |
| --- | ---: | ---: | --- |
| `foundry-solidity-test-authoring` | 9/10 | 1 | 8 |
| `foundry-forge-solidity-test-writing` | 8/10 | 2 | 2, 10 |

With the old name, the model opened the skill to check applicability. Both extra reads with the new name were attempts to find coverage report format guidance. One additional miss in ten trials gives little evidence about the direction of the effect. The focused trials are excluded from the full-run totals below.

### Three full rounds

The [previous default runs](#default-routing-after-the-solidity-and-foundry-renames) supply the baseline. We ran the unchanged repository runner three consecutive times with the new name.

| Run | Previous name | New name | Extra reads with new name | Missed | Unscored | Exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | [18/18](routing-2026-12-13/all-renamed-default-1.json) | [17/18](routing-2026-12-13/forge-default-1.json) | 1 | 0 | 0 | 1 |
| 2 | [17/18](routing-2026-12-13/all-renamed-default-2.json) | [18/18](routing-2026-12-13/forge-default-2.json) | 0 | 0 | 0 | 0 |
| 3 | [18/18](routing-2026-12-13/all-renamed-default-3.json) | [18/18](routing-2026-12-13/forge-default-3.json) | 0 | 0 | 0 | 0 |
| **Total** | **53/54 (98.1%)** | **53/54 (98.1%)** | **1** | **0** | **0** | |

Both names matched the same 17 prompts in every round. The Python converter matched in two of three rounds under each name. With the new name, the first round included an extra Foundry read to check whether report conversion was covered. The model skipped that read in rounds 2 and 3. Neither name achieved three consecutive perfect runs. These results show no improvement on this prompt set.

## Default routing after the Solidity and Foundry renames

On 2026-12-13 we kept `solana-anchor-security-and-migration` and renamed two skills together. `solidity-security-guard` became `solidity-contract-security-audit`, and `foundry-test-patterns` became `foundry-solidity-test-authoring`. The [preceding three default runs](#default-routing-after-the-anchor-rename) provide the baseline.

Both sets used Codex CLI 0.177.4 with default discovery (`discoveryArgs: []`, descriptions omitted), `gpt-6.2-sol` at low reasoning effort and the same runner. Each run used [all 18 prompts](trigger-cases.json). Only the directories, names, headings and corresponding identifiers changed. The descriptions, guidance and exact-set scoring stayed fixed. We retained all three consecutive runs and checked each recorded load set against its local trace.

| Run | Before | After | Extra loads after | Missed after | Unscored after | Exit after |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | [16/18](routing-2026-12-13/renamed-default-1.json) | [18/18](routing-2026-12-13/all-renamed-default-1.json) | 0 | 0 | 0 | 0 |
| 2 | [16/18](routing-2026-12-13/renamed-default-2.json) | [17/18](routing-2026-12-13/all-renamed-default-2.json) | 1 | 0 | 0 | 1 |
| 3 | [16/18](routing-2026-12-13/renamed-default-3.json) | [18/18](routing-2026-12-13/all-renamed-default-3.json) | 0 | 0 | 0 | 0 |
| **Total** | **48/54 (88.9%)** | **53/54 (98.1%)** | **1** | **0** | **0** | |

Extra Foundry reads fell from four to one and extra Solidity reads fell from two to zero. Neither set had missing loads or unscored turns. Grouping by the expected skill gives the following exact matches.

| Expected set | Before | After |
| --- | ---: | ---: |
| Solidity alone | 13/15 | 15/15 |
| Anchor alone | 15/15 | 15/15 |
| Foundry alone | 11/12 | 12/12 |
| No repository skill | 9/12 | 11/12 |

Only `foundry-06-python` still varied. It asks for Python to convert a Forge coverage report from JSON to CSV. In round 2 the model read the Foundry entry to check applicability, then concluded it did not apply. That read counts as an extra load. Rounds 1 and 3 skipped the entry. This prompt improved from 1/3 to 2/3. All other prompts matched in every new run.

Two runs achieved 18/18. The three runs do not demonstrate consistent perfect selection. Both names changed together, so this comparison cannot isolate each name's contribution or rule out model variability.

## Default routing after the Anchor rename

On 2026-12-13 we renamed `evm-to-anchor-migrator` to `solana-anchor-security-and-migration` and ran the default command above three consecutive times. Codex CLI 0.177.4 used its default skill discovery with descriptions omitted (`discoveryArgs: []`). The runner kept `gpt-6.2-sol`, low reasoning effort and isolated read-only projects. No discovery override or user configuration was applied.

The directory, frontmatter name, heading and corresponding identifiers changed. The descriptions, guidance, [18 prompts](trigger-cases.json) and exact-set rule stayed the same. Each project contained one copy of the renamed skill. We kept every run and checked the observed sets against the completed commands in the local traces.

| Evidence | Exact sets | Extra loads | Missed loads | Unscored | Exit |
| --- | ---: | ---: | ---: | ---: | ---: |
| [Round 1](routing-2026-12-13/renamed-default-1.json) | 16/18 | 2 | 0 | 0 | 1 |
| [Round 2](routing-2026-12-13/renamed-default-2.json) | 16/18 | 2 | 0 | 0 | 1 |
| [Round 3](routing-2026-12-13/renamed-default-3.json) | 16/18 | 2 | 0 | 0 | 1 |
| **Total** | **48/54 (88.9%)** | **6** | **0** | **0** | |

The [last default run before the rename](trigger-2026-12-13-final.json) scored 17/18. Its only mismatch was `solidity-06-anchor`, which loaded both the Anchor and Solidity entries. After the rename, that prompt loaded only Anchor in all three rounds. Across the five prompts per round expecting Anchor, exact matches went from 4/5 in that earlier run to 15/15. The renamed skill was never loaded on the 39 remaining turns. The single earlier run provides a reference point. These samples cannot establish that renaming caused the other scores to change.

| Prompt | Expected from this repository | Extra skill | Rounds |
| --- | --- | --- | --- |
| `solidity-04-uups` | Solidity | Foundry | 1 |
| `foundry-05-hardhat` | None | Solidity | 1 |
| `anchor-05-evm-only` | Solidity | Foundry | 2 |
| `foundry-06-python` | None | Foundry | 2, 3 |
| `foundry-01-reverts` | Foundry | Solidity | 3 |

In three mismatches, the model announced both security review and testing skills before reading either. On the Hardhat task it consulted the Solidity guard for assertion guidance. On both Python misses it opened Foundry to check coverage report guidance, then recognized the task as file conversion. All count as extra reads. The full suite never reached 18/18 with these defaults.

## Skill discovery modes

The default command preserves the CLI's discovery settings. To test with descriptions visible before skill selection on CLI versions supporting `omit_skill_descriptions`, run the following command.

```sh
node scripts/eval-triggers.mjs --with-descriptions > trigger-results-visible.json
```

This supplies `--disable omit_skill_descriptions` to each Codex invocation. The result records the exact flags in `discoveryArgs`. An empty array means CLI defaults. Earlier reports predate this field. The flag affects every available skill, including user-installed skills. It leaves prompts, expected sets and the scoring rule unchanged. It does not change the user's Codex configuration.

For an interactive Codex CLI session, use `codex --disable omit_skill_descriptions` to give the model the same discovery information. Check `codex features list` for support in the installed version. Other clients may present different catalogs.

### Anchor-only review · 2026-12-13

On this machine, `codex features list` reported `omit_skill_descriptions` enabled in CLI 0.177.4. In an isolated consumer project, `codex debug prompt-input` showed all three names and paths and omitted all three descriptions. Disabling that feature exposed the descriptions. The default catalog gives little indication that `evm-to-anchor-migrator` also covers standalone Anchor reviews.

We repeated the exact `solidity-06-anchor` prompt in three fresh sessions per condition using `gpt-6.2-sol` at low reasoning effort. Only the local case IDs were suffixed to keep the traces separate.

| Condition and results | Only the intended skill | Both skills | Neither |
| --- | ---: | ---: | ---: |
| [CLI defaults](routing-2026-12-13/probe-control.json) | 1 | 1 | 1 |
| [Descriptions visible](routing-2026-12-13/probe-visible.json) | 3 | 0 | 0 |
| [Temporary rename with CLI defaults](routing-2026-12-13/probe-renamed.json) | 3 | 0 | 0 |

The dual load came from one command reading the first 80 lines of both entries. The agent then selected Anchor for its reply. This suggests uncertainty during discovery. In the rename probe only the directory, frontmatter name and corresponding expected ID changed to `solana-anchor-security-and-migration`. This probe preceded the repository rename. Earlier reports retain the identifiers used at the time.

### Three consecutive full runs with descriptions visible before the rename

All three runs used `node scripts/eval-triggers.mjs --with-descriptions` with identical skills, the original 18 prompts, the same model and CLI, and the same exact-set scoring rule. No round was discarded. We checked the recorded sets against the completed commands in each private trace.

| Evidence | Exact sets | Extra loads | Missed loads | Unscored | Exit |
| --- | ---: | ---: | ---: | ---: | ---: |
| [Round 1](routing-2026-12-13/round-1.json) | 18/18 | 0 | 0 | 0 | 0 |
| [Round 2](routing-2026-12-13/round-2.json) | 18/18 | 0 | 0 | 0 | 0 |
| [Round 3](routing-2026-12-13/round-3.json) | 18/18 | 0 | 0 | 0 | 0 |

All 54 turns matched. The Anchor-only review loaded just the Anchor skill from this repository in all six attempts with descriptions visible, including the three focused probes. The feature affects the entire catalog. Other installed skills appeared in 48 of the 54 full-run traces and are outside the scoring scope. These results apply to this configuration and prompt set. They do not establish stable default-mode selection or isolate the effect of one description.

## Earlier default-mode reruns · 2026-12-13

All four rounds used Codex CLI 0.177.4, `gpt-6.2-sol`, low reasoning effort and the original [18 prompts and expected sets](trigger-cases.json). All 72 turns completed. The initial descriptions were identical to commit `e29d3e5`. We changed the skill guidance and descriptions between rounds, keeping the runner and scoring rules fixed.

| Run and per-case evidence | Exact sets | Extra loads | Missed loads | Cases with a mismatch |
| --- | ---: | ---: | ---: | --- |
| [Initial](trigger-2026-12-13-initial.json) | 16/18 | 1 | 1 | `solidity-06-anchor`, `anchor-03-token2022` |
| [Retest](trigger-2026-12-13-retest.json) | 16/18 | 2 | 0 | Same two cases, both loaded the Solidity guard as well as Anchor |
| [Updated descriptions](trigger-2026-12-13-updated.json) | 15/18 | 2 | 2 | Same two cases plus `foundry-06-python` |
| [Final](trigger-2026-12-13-final.json) | 17/18 | 1 | 0 | `solidity-06-anchor` |

The final version names initial review intake and token integrations in the Anchor description and excludes Solana and SPL work from the Solidity guard. All 14 expected loads occurred, including the Token-2022 case. The four cases expecting no repository skills stayed empty. In the Anchor-only escrow case the agent read both skills together, then used the Anchor guidance in its response. This remains an extra load under the original rule. The runner exited with status 1 for every round. Single runs per version do not establish stable selection rates.

See the [same-source review scores](paired/2026-12-13/README.md) for the separate question of what guidance adds once loaded.

## Historical run · 2026-12-07

[Per-case results](codex-trigger-results.json) · [Same prompts with the current skill names](trigger-cases.json)

| Group | Cases matching the full expected set | False positives | False negatives |
| --- | ---: | ---: | ---: |
| Solidity Security Guard | 6/6 | 0 | 0 |
| EVM to Anchor Migrator | 6/6 | 0 | 0 |
| Foundry Test Patterns | 6/6 | 0 | 0 |

Codex CLI 0.174.0-alpha.17, model `gpt-6.2-sol`, low reasoning effort. All 18 first turns completed. In `solidity-06-anchor` the observed skill was the Anchor migrator. In `anchor-05-evm-only` it was the Solidity guard. The other four negative controls loaded none of the three. This run measures first-turn selection for these prompts. The local examples test program behavior separately.

For task-output quality, see the [paired source reviews and scoring rubric](paired/README.md).
