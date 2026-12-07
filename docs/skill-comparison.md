# Web3 skill comparison · 2026-12-07

This snapshot covers five public skills relevant to contract review, Anchor migration or Foundry testing. Counts are the displayed values from each skills.sh detail page. Stars belong to the entire GitHub repository. Installs belong to that skill listing. The sample includes widely installed skills and narrowly used skills from established repositories.

| Skill | Repository stars | Skill installs | Practice relevant to this project |
| --- | ---: | ---: | --- |
| Trail of Bits · differential-review | 8.7K | 12.8K | For a PR, trace affected callers and use repository history to explain the scope and confidence of a finding. [Listing](https://skills.sh/trailofbits/skills/differential-review) |
| Pashov · solidity-auditor | 1.3K | 1.0K | Include deployment and initialization scripts in the review boundary because they supply constructor arguments and transfer authority. [Listing](https://skills.sh/pashov/skills/solidity-auditor) |
| Solana Foundation · solana-dev | 601 | 123.4K | Connect program accounts to a generated client and choose the local execution environment according to the claim being tested. [Listing](https://skills.sh/solana-foundation/solana-dev-skill/solana-dev) |
| Pashov · fizz | 1.3K | 250 | Separate fast Foundry checks from long-running invariant campaigns and retain their configurations and artifacts. [Listing](https://skills.sh/pashov/skills/fizz) |
| OpenZeppelin Contracts · testing | 27.2K | 1 | Choose fuzzing, symbolic checking or formal verification based on the property. Its test conventions are tailored to OpenZeppelin's own contracts. [Listing](https://skills.sh/openzeppelin/openzeppelin-contracts/testing) · [Upstream instructions](https://github.com/OpenZeppelin/openzeppelin-contracts/blob/master/.claude/skills/testing/SKILL.md) |

## Changes adopted from the comparison

| Scope | Implementation | What to verify |
| --- | --- | --- |
| Solidity PR review | The [report template](../skills/solidity-security-guard/assets/audit-report-template.md) maps changed helpers to all reachable entry points, configured values and regression tests. | The [worked example](../examples/solidity-audit-demo/EXPECTED_FINDINGS.md) traces withdrawal and swap to the same payout helper. The local oracle is traceable to test setup. A production deployment still needs its adapter and feed configuration. |
| Anchor client compatibility | The [local transaction test](../examples/anchor-migration-demo/tests/settlement.py) compares the generated IDL with the independently specified ABI before signing release and refund. | Compare ordered account roles, privileges and instruction bytes. Use the [event mapping](../examples/anchor-migration-demo/EXPECTED_REVIEW.md) to translate the two EVM events into indexer inputs. |
| Foundry handler coverage | The [demo runner](../examples/foundry-test-demo/event-regression.mjs) reports attempts, successful transitions and skips for each selector. | Reconcile handler totals with Forge across every run. If an arithmetic property needs additional evidence, the [optional symbolic guidance](../skills/foundry-test-patterns/references/fuzz-and-invariant-patterns.md) specifies the domain, bounds and unresolved cases. |

The [paired review scores](../evals/paired/README.md) describe the inputs from commit `2ef2ca6` recorded before these changes.
