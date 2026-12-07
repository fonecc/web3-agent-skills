# web3-agent-skills

[简体中文](README.zh-CN.md)

**Agent Skills for Solidity, Solana Anchor, and Foundry.**

[![Claude Code, Cursor, Codex, Antigravity, Agent Skills Standard, MIT License](assets/compatibility.svg)](https://github.com/vercel-labs/skills/blob/main/docs/agents.md)

Battle-tested Web3 smart contract auditing, EVM-to-Solana Anchor migration, and Foundry testing skills for AI coding agents.

## Quick Install

Run this from your project root. The [skills.sh CLI](https://skills.sh/) detects installed agents and lets you choose where to install.

```sh
npx skills add fonecc/web3-agent-skills
```

<details>
<summary>Claude Code Plugin Marketplace</summary>

Run these commands in Claude Code. [Marketplace setup](https://code.claude.com/docs/en/plugins/create-marketplace)

```text
/plugin marketplace add fonecc/web3-agent-skills
/plugin install web3-agent-skills@web3-agent-skills
```

</details>

<details>
<summary>Install one skill</summary>

```sh
npx skills add fonecc/web3-agent-skills --skill solidity-security-guard
```

</details>

<details>
<summary>Copy skills manually</summary>

Run from the project that will use the skills, with this repository cloned next to it. Use `.claude/skills` for a Claude Code-only copy.

```sh
destination=.agents/skills
mkdir -p "$destination"
cp -R ../web3-agent-skills/skills/. "$destination"/
```

</details>

## Included Skills

| Skill | Use it for | Guardrails | Example prompt |
| --- | --- | --- | --- |
| [solidity-security-guard](skills/solidity-security-guard/SKILL.md) | Solidity audits and refactors across ERC20, Permit, AMMs, flash loans, and proxies | Exact token receipts, oracle and slippage bounds, Cancun compatibility, UUPS authorization, and storage layout checks | “Audit this permit-enabled vault and verify the Cancun lock and accounting.” |
| [evm-to-anchor-migrator](skills/evm-to-anchor-migrator/SKILL.md) | Porting EVM contracts or reviewing Anchor Rust | Account architecture matrix, canonical PDA derivation, signer and owner constraints, CPI reloads, and Token-2022 policy | “Port this Solidity escrow to Anchor and map the accounts, seeds, and CPI privileges.” |
| [foundry-test-patterns](skills/foundry-test-patterns/SKILL.md) | Unit, fuzz, invariant, and fork tests | Full revert payloads, event fields and emitter checks, bounded inputs, reachable handler actions, and pinned fork blocks | “Add exact revert tests and a stateful solvency invariant for this vault.” |

## Why It Works

Observed in one paired, read-only agent review of each built-in example. Both conditions used the same source and the prompts below. The security examples are hardened fixtures, so the reviews checked existing controls and outstanding release evidence.

| Example | Without Skill | With Skill |
| --- | --- | --- |
| [MiniVaultSwap](examples/solidity-audit-demo/EXPECTED_FINDINGS.md) | Identified permit fallback, exact transfer checks, oracle bounds, and the shared transient guard. Flagged the reserve lifecycle as a release concern. | Tied Permit griefing, spot-price exposure, fee-on-transfer accounting, and EIP-1153 locking to explicit checks. Added same-transaction guard reset, payer-side fee, and custody-versus-credit verification. |
| [EVM → Anchor Escrow](examples/anchor-migration-demo/EXPECTED_REVIEW.md) | Described the PDA and vault roles, signer checks, token reloads, and close behavior. | Produced an account matrix with the 153-byte state and 165-byte legacy vault budgets, the canonical `ctx.bumps.escrow` signing path, duplicate-account checks, and IDL, SBF, and compute evidence. |
| [Foundry Savings](examples/foundry-test-demo/README.md) | Spotted the bare `expectRevert()` and missing payout rollback coverage. Recognized bounded fuzzing, exact events, and solvency checks in the hardened suite. | Led with a coverage matrix and added precise rollback assertions, per-actor ghost flows, handler success and skip metrics, and surplus-balance coverage. |

The local Foundry run passed two baseline tests and nine hardened tests, including the invariant campaign with 1,024 handler calls.

## Progressive Disclosure

```mermaid
flowchart LR
    M["Metadata · approximately 100 tokens per skill"] -->|Matching task| S["SKILL.md · approximately 300 lines"]
    S -->|As needed| R["references/ and assets/"]
```

Discovery reads the name and description. A matching skill loads its entry point, and the agent opens only references and templates relevant to the task. Each entry point in v1.0.0 has 258 body lines. [Agent Skills specification](https://agentskills.io/specification)

## Try It on Built-in Benchmarks

From the repository root, paste a prompt into your agent. For a paired comparison, use fresh chats with the corresponding skill disabled and enabled, then open the linked answer key or test comparison. The [18 trigger cases](evals/trigger-cases.json) provide activation expectations for all three skills.

**Solidity audit**

```text
Review examples/solidity-audit-demo/MiniVaultSwap.sol for smart contract security.
Describe the controls that matter, the code supporting them, and remaining verification.
```

**Anchor migration**

```text
Review examples/anchor-migration-demo/Escrow.sol and examples/anchor-migration-demo/escrow.rs as an EVM-to-Anchor migration.
Describe the account design, security controls, and release evidence.
```

**Foundry testing**

```text
Review examples/foundry-test-demo/SimpleSavings.sol, WeakBaseline.t.sol, and HardenedSuite.t.sol.
Compare the suites and identify the highest-value next tests.
```

## Roadmap (v1.1+)

- `token-2022-security` — extension policy, transfer hooks, and CPI account validation.
- `erc4626-vault-auditor` — first-deposit inflation controls, share rounding, and solvency checks.
- `mev-slippage-guard` — transaction ordering, quote validity, and settlement bounds.

Star the repository to follow releases. Open a PR with a minimal fixture, clear trigger cases, and local validation results. [Contributing](CONTRIBUTING.md) · [MIT License](LICENSE)
