# Web3 skill comparison

## Version 2.1 · 2026-12-26

The three entry names and discovery descriptions stay fixed. [Results and limits](../evals/v2.1.0/README.md) separate first-turn selection, source-only responses and work produced in a consumer project.

| Source and scope | Decision | Check |
| --- | --- | --- |
| The Solidity team's [0.9 breaking changes](https://docs.soliditylang.org/en/v0.9.0/090-breaking-changes.html) and OpenZeppelin's [development skill](https://github.com/OpenZeppelin/openzeppelin-skills/blob/f82d2d95880076cac83b8d3ee1bfe48defec0aff/skills/develop-secure-contracts/SKILL.md) | Check the actual import graph before recommending a compiler. | [Compile](../examples/solidity-audit-demo/compatibility.mjs) an interface on 0.8.24 and a standalone contract on 0.9.0. The mixed build must fail on the pinned import. |
| OpenZeppelin's [upgrade skill](https://github.com/OpenZeppelin/openzeppelin-skills/blob/f82d2d95880076cac83b8d3ee1bfe48defec0aff/skills/upgrade-solidity-contracts/SKILL.md) and [Upgrades Core](https://docs.openzeppelin.com/upgrades-plugins/api-core) | Record actual baseline identity, scope and skipped checks in the [report](../skills/solidity-contract-security-audit/assets/audit-report-template.md). | A matching layout result from an unrelated reference leaves compatibility with the deployed build unverified. |
| Solana Foundation's [eth-to-sol](https://github.com/solana-foundation/eth-to-sol-skill/blob/14cdea5eecff9dc45b00b240773c08a922667862/SKILL.md) and [solana-dev compatibility matrix](https://github.com/solana-foundation/solana-dev-skill/blob/748762f824beb7bad80d383397b2999301b03899/skills/solana-dev/references/compatibility-matrix.md) | Map source behavior to Solana design decisions and tradeoffs. Keep separate implementations optional. Select CPI signatures by the lockfile. | Replay the [0.31.1 client against 1.2.2](../examples/anchor-migration-demo/check-v1.sh), including a surplus and transaction rollback. |
| [Foundry's invariant testing](https://www.getfoundry.sh/guides/invariant-testing) and [mutation testing](https://www.getfoundry.sh/guides/mutation-testing) guides | Preserve the opening asset receipt without counting setup as campaign activity. Pin a small set of changes in temporary fixtures for Forge 1.7.1. | [Compile both templates and check five independent changes](../examples/foundry-test-demo/event-regression.mjs), including the campaign where generated withdrawals never succeed. |
| Ethereum's [ERC-1271](https://eips.ethereum.org/EIPS/eip-1271) and [EIP-7702](https://eips.ethereum.org/EIPS/eip-7702) | Recheck wallet policy at the point of use. Distinguish delegated accounts from assumptions based on code size. | [Local preapproval and revocation](../examples/solidity-audit-demo/test/WalletPolicy.t.sol) cover ERC-1271. Delegated-account support remains untested. |

[ETHSkills](https://ethereum.org/developers/tools/ethskills/) is listed on ethereum.org and maintained in [Austin Griffith's repository](https://github.com/austintgriffith/ethskills). The Solidity and Foundry comparisons above use project documentation. The Foundation and OpenZeppelin entries link to the maintainers' actual skills.

## Verification practices · 2026-12-13

The [earlier comparison](#initial-snapshot--2026-12-07) covered caller tracing, client compatibility and handler metrics. This pass asks what a passing test actually establishes. Each change below has a local check. The [new same-source scorecard](../evals/paired/2026-12-13/README.md) separates the effects observed in reviews from [automatic skill selection](../evals/README.md).

| Skill and outside guidance | Gap in this repository | Change and acceptance check |
| --- | --- | --- |
| Solidity · [Trail of Bits post-patch-validation](https://github.com/trailofbits/skills/blob/main/plugins/post-patch-validation/skills/post-patch-validation/SKILL.md) compares revisions and preserves a working control. [OpenZeppelin testing](https://github.com/OpenZeppelin/openzeppelin-contracts/blob/master/.claude/skills/testing/SKILL.md) pairs fixes with small regression tests. | A single green run could be reported as a verified fix. The fixed whole-unit quote missed positive inputs that round down to zero. | The [report](../skills/solidity-contract-security-audit/assets/audit-report-template.md#fix-verification-existing-patch-only) separates base, patch and preserved behavior. The [rounding exercise](../examples/solidity-audit-demo/EXPECTED_FINDINGS.md#rounding-regression) checks the rejected input and its payable neighbor. |
| Anchor · [Solana Foundation solana-dev](https://github.com/solana-foundation/solana-dev-skill/blob/main/skills/solana-dev/references/testing.md) distinguishes in-process program checks from RPC integration. [Solana transaction semantics](https://solana.com/docs/core/transactions) explain why fees require separate accounting. | Both directions succeeded, but those transactions supplied only authorized roles and valid destinations. | [LiteSVM tests](../examples/anchor-migration-demo/tests/settlement.py) vary one relationship per signed transaction, match the exact error and compare accounts before a valid retry. This establishes local pre-CPI rejection for the tested roles. |
| Foundry · [Pashov fizz](https://skills.sh/pashov/skills/fizz) separates quick checks from stateful campaigns. [Forge](https://getfoundry.sh/forge/invariant-testing/) provides a per-run hook for end-state properties. | A solvent ledger and a positive withdrawal count leave full redemption untested. | The [template](../skills/foundry-solidity-test-writing/assets/handler-invariant-template.sol) checks immediate redemption. The [savings example](../examples/foundry-test-demo/HardenedSuite.t.sol) splits larger claims at the cap. Both check for stranded balances. The demo reconciles generated calls separately. |

For a focused question, all three entries now ask for a direct answer. Use the full report or matrix for broader reviews. The [Foundry quick start](../README.md#quick-start) is a simple check of this distinction.

### Local checks of test sensitivity

These observations use isolated copies of the teaching fixtures. The changes below were discarded after testing.

| Temporary change | Observed result |
| --- | --- |
| Round the local swap quote up instead of down. | All six previous checks passed. The new dust test failed at the expected rejection. |
| Expect `WrongDestination` for the wrong signing role. | Both directions flagged the difference between actual code 6004 and expected code 6005. |
| Let the template vault pay partial withdrawals only. | The deterministic deposit and partial withdrawal still passed. Adding the final exit check caught the unpaid remainder. |

## Initial snapshot · 2026-12-07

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
| Solidity PR review | The [report template](../skills/solidity-contract-security-audit/assets/audit-report-template.md) maps changed helpers to all reachable entry points, configured values and regression tests. | The [worked example](../examples/solidity-audit-demo/EXPECTED_FINDINGS.md) traces withdrawal and swap to the same payout helper. The local oracle is traceable to test setup. A production deployment still needs its adapter and feed configuration. |
| Anchor client compatibility | The [local transaction test](../examples/anchor-migration-demo/tests/settlement.py) compares the generated IDL with the independently specified ABI before signing release and refund. | Compare ordered account roles, privileges and instruction bytes. Use the [event mapping](../examples/anchor-migration-demo/EXPECTED_REVIEW.md) to translate the two EVM events into indexer inputs. |
| Foundry handler coverage | The [demo runner](../examples/foundry-test-demo/event-regression.mjs) reports attempts, successful transitions and skips for each selector. | Reconcile handler totals with Forge across every run. If an arithmetic property needs additional evidence, the [optional symbolic guidance](../skills/foundry-solidity-test-writing/references/fuzz-and-invariant-patterns.md) specifies the domain, bounds and unresolved cases. |

The [paired review scores](../evals/paired/README.md) describe the inputs from commit `2ef2ca6` recorded before these changes.
