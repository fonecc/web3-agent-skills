# Skill routing benchmark

From the checkout root, run the structural validator with Node.js 24. Then run the behavioral evaluation with an authenticated Codex CLI and model access:

```sh
node scripts/validate-skills.mjs
node scripts/eval-triggers.mjs > trigger-results.json
```

The second command makes 18 model calls. It starts one ephemeral read-only session per prompt, in a new empty consumer project containing copies of the three skills. Each agent sees the original prompt, skill metadata and a common first-turn scope. The answer key, other cases and example source files are outside its project. User-installed skills may also be available. Only the three skills in this repository count toward the score.

The runner records a load when a completed command returns a skill entry's frontmatter in the Codex JSONL trace. A mention in a reply alone does not count. It compares the set of observed loads to `expectedSkills`. A missing expected load is a false negative. An extra observed load is a false positive. A failed or incomplete model call is unscored. Any mismatch or unscored case gives the runner a nonzero exit status. The CLI version and requested model are recorded with each run. To retain local tool traces for inspection, point `EVAL_TRACE_DIR` at an existing private directory. Traces can contain local paths and installed skill contents.

## Recorded run

[Per-case results](codex-trigger-results.json) · [Original prompts and expected sets](trigger-cases.json)

| Group | Cases matching the full expected set | False positives | False negatives |
| --- | ---: | ---: | ---: |
| Solidity Security Guard | 6/6 | 0 | 0 |
| EVM to Anchor Migrator | 6/6 | 0 | 0 |
| Foundry Test Patterns | 6/6 | 0 | 0 |

Codex CLI 0.174.0-alpha.17, model `gpt-6.2-sol`, low reasoning effort. All 18 first turns completed. In `solidity-06-anchor` the observed skill was the Anchor migrator. In `anchor-05-evm-only` it was the Solidity guard. The other four negative controls loaded none of the three. This run measures first-turn selection for these prompts. The local examples test program behavior separately.

For task-output quality, see the [paired source reviews and scoring rubric](paired/README.md).
