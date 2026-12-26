# web3-agent-skills

[简体中文](README.zh-CN.md)

Audit Solidity contracts, review Solana Anchor programs, migrate EVM contracts to Anchor, and write Foundry tests with your coding agent.

[![CI](https://img.shields.io/github/actions/workflow/status/fonecc/web3-agent-skills/validate.yml?branch=main&label=CI)](https://github.com/fonecc/web3-agent-skills/actions/workflows/validate.yml)
[![Benchmarked with skill-trigger](https://img.shields.io/badge/Benchmarked%20with-skill--trigger-0969da)](https://github.com/fonecc/skill-trigger)
[![Claude Code, Cursor, Codex, Antigravity, Agent Skills Standard, MIT License](assets/compatibility.svg)](https://github.com/vercel-labs/skills/blob/main/docs/agents.md)

## Quick start

1. **Install** from your project root. Include `foundry-solidity-test-writing` if prompted.

   ```sh
   npx skills add fonecc/web3-agent-skills
   ```

2. **Ask in a new agent chat** “Use foundry-solidity-test-writing to assert that `vault.withdraw(0)` reverts with `SimpleSavings.ZeroAmount()` from the vault.”
3. **Check the answer** for `vm.expectRevert(SimpleSavings.ZeroAmount.selector, address(vault));` [See the full test](examples/foundry-test-demo/HardenedSuite.t.sol#L96-L103).

[Run the event regression shown below](#try-it-on-built-in-benchmarks) · [Installation options on skills.sh](https://skills.sh/docs/cli)

[![Foundry benchmark replay: both weak tests pass after the withdrawal event changes. The hardened test expects 2 ETH and catches the emitted 0 ETH.](assets/withdrawal-event.gif)](examples/foundry-test-demo/README.md)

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
npx skills add fonecc/web3-agent-skills --skill solidity-contract-security-audit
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

## Why It Works

| Check | Result | What we compared |
| --- | --- | --- |
| [Review scores](evals/v2.1.0/README.md#source-reviews) | **24/36 → 36/36** | Three rounds on identical code, without and with v2.1 guidance. The v2.0 guided baseline scored 35/36. |
| [Default skill selection](evals/v2.1.0/README.md#skill-selection) | **54/54 → 54/54** | Both versions matched all 18 original prompts in each of three rounds. The [separate extension](evals/trigger-extended.json) went from 23/24 to 24/24 in a single run per version. |
| [Withdrawal event regression](examples/foundry-test-demo/README.md) | **Missed → caught** | Both baseline tests passed when the event logged 0 ETH. The hardened test expected 2 ETH and flagged the mismatch. |

<details>
<summary>December 7, 2026 · Earlier review scores and MiniVaultSwap test diff</summary>

The scores below use inputs from commit `2ef2ca6`, with one source-only Codex review per arm and example. Each pair received the same numbered code and question. The treatment also received its skill and supporting files. The two security fixtures contain existing protections. The rubric rewards evidence and deducts points for reporting an implemented protection as missing. [Six full responses, rubric and scores](evals/paired/README.md)

| Example | Without Skill | With Skill |
| --- | --- | --- |
| MiniVaultSwap | **3/4.** Recognized allowance fallback, quote trust, balance deltas and the transient guard. | **4/4.** Also requested two valid sequential calls in one transaction to verify guard reset. |
| Anchor escrow | **3/4.** Mapped settlement roles, post-CPI balances, vault closure and retained state. | **4/4.** Connected canonical seed derivation to the CPI signer. An additional payer-ownership finding remains unverified. |
| Foundry savings | **3/4.** Identified exact assertions and the uncovered payout rollback branch. | **4/4.** Also distinguished successful handler actions from invocations that return early. |

### MiniVaultSwap audit · which test is missing?

On 2026-12-07, two fresh Codex sessions (gpt-6.2-sol) received the same release-review prompt, contract, test suite and build files. Only the second received Solidity Security Guard and its supporting files. Both recommended holding production deployment. Below are their exact requests for additional tests (− baseline, + with Skill).

```diff
- Add coverage for successful permit, insufficient fallback allowance, callback reentrancy, quote and deadline boundaries, and depleted output inventory.
+ Request passing tests for real permit success, replay and insufficient allowance, nested callback rejection, multi-user custody covering aggregate credit, and settlement boundaries for quote age, expiry, mixed decimals, dust, and insufficient output reserves.
```

Both reviews asked for quote-boundary tests. The second named mixed token decimals and dust. The original fixture always returned `2e18`. The new [dust test](examples/solidity-audit-demo/EXPECTED_FINDINGS.md#rounding-regression) uses `5e17` to check rejection at one input unit and settlement at two. Mixed token decimals remain untested. [Without Skill](evals/paired/solidity-2026-12-07/solidity-without.md) · [With Skill](evals/paired/solidity-2026-12-07/solidity-with.md) · [Prompt and hashes](evals/paired/solidity-2026-12-07/manifest.json) · [Original fixture rate](https://github.com/fonecc/web3-agent-skills/blob/e29d3e5acf971b99f46d553266c038a88b84b7a1/examples/solidity-audit-demo/test/MiniVaultSwap.t.sol#L24-L33) · [Zero-output check](examples/solidity-audit-demo/MiniVaultSwap.sol#L80-L81)

</details>

<!-- skill-trigger:start -->
## skill-trigger [![skill-trigger](https://img.shields.io/badge/skill--trigger-Local%20routing%3A%20100%25-0969da)](https://github.com/fonecc/skill-trigger)

Routing eligible: 3/3

**Local routing** · Accuracy: 18/18 (100.0%) · Precision: 100.0% · Recall: 100.0% · F1: 100.0% · FPR: 0.0%

| Skill | Lint | Est. Always-On | Est. Body | Budget Grade | Recall | FPR |
| --- | --- | ---: | ---: | :---: | ---: | ---: |
| foundry-solidity-test-writing | pass | 113 | 6115 | C | 100.0% | 0.0% |
| solana-anchor-security-and-migration | pass | 131 | 6859 | C | 100.0% | 0.0% |
| solidity-contract-security-audit | pass | 104 | 6734 | C | 100.0% | 0.0% |

<sub>Benchmarked with [skill-trigger](https://github.com/fonecc/skill-trigger) · Mode: local · 18 cases</sub>
<!-- skill-trigger:end -->

This local simulation ranks skill names and descriptions against [18 prompts](evals/trigger-cases.json) using BM25. The [Codex benchmark](evals/README.md) measures which skills the agent actually loads.

<!-- Refresh with npx @fonecc/skill-trigger ./skills --eval ../evals/trigger-cases.json --update-readme README.md -->

## Included Skills

<details>
<summary>Upgrading from earlier skill names</summary>

When upgrading, update explicit calls and `--skill` arguments to use the new names below. For manual installs, replace the old directories to avoid duplicate discovery.

| Previous name | Current name |
| --- | --- |
| `solidity-security-guard` | `solidity-contract-security-audit` |
| `evm-to-anchor-migrator` | `solana-anchor-security-and-migration` |
| `foundry-test-patterns` / `foundry-solidity-test-authoring` / `foundry-forge-solidity-test-writing` | `foundry-solidity-test-writing` |

</details>

| Skill | Use it for | Guardrails | Example prompt |
| --- | --- | --- | --- |
| [solidity-contract-security-audit](skills/solidity-contract-security-audit/SKILL.md) | Solidity audits and refactors across ERC20, Permit, AMMs, flash loans, and proxies | Exact token receipts, oracle and slippage bounds, Cancun compatibility, UUPS authorization, and storage layout checks | “Audit this permit-enabled vault and verify the Cancun lock and accounting.” |
| [solana-anchor-security-and-migration](skills/solana-anchor-security-and-migration/SKILL.md) | Porting EVM contracts or reviewing Anchor Rust | Account architecture matrix, canonical PDA derivation, signer and owner constraints, CPI reloads, and Token-2022 policy | “Port this Solidity escrow to Anchor and map the accounts, seeds, and CPI privileges.” |
| [foundry-solidity-test-writing](skills/foundry-solidity-test-writing/SKILL.md) | Unit, fuzz, invariant, and fork tests | Full revert payloads, event fields and emitter checks, bounded inputs, reachable handler actions, and pinned fork blocks | “Add exact revert tests and a stateful solvency invariant for this vault.” |

## Progressive Disclosure

```mermaid
flowchart LR
    M["Metadata · approximately 100 tokens per skill"] -->|Matching task| S["SKILL.md · about 260 lines"]
    S -->|As needed| R["references/ and assets/"]
```

Some clients show only names and paths during discovery. For a compiler-only review, name the skill explicitly, for example “Use solidity-contract-security-audit to check our solc version against the pinned OpenZeppelin imports.” The agent can then read the entry and open references or templates as needed. [Comparison with related skills](docs/skill-comparison.md) · [Agent Skills specification](https://agentskills.io/specification)

## Try It on Built-in Benchmarks

The installer copies skills into your project. The example source files live in this repository. From a directory where you keep projects, create a separate checkout and install its skills locally.

```sh
git clone https://github.com/fonecc/web3-agent-skills.git
cd web3-agent-skills
npx skills add ./
```

**First demo · catch a wrong event amount**

With Node.js 24, Git and Foundry 1.7.1 installed, run this from the checkout root. The runner executes 12 example tests and 7 tests from the two distributed templates. It changes one behavior at a time in a temporary copy. Both weak tests still pass when the withdrawal event logs zero. The hardened assertion catches the wrong amount. Four more checks cover error arguments, accounting, redemption and successful handler activity.

```sh
node examples/foundry-test-demo/event-regression.mjs
```

Open this checkout as your agent workspace and start a fresh chat. Paste one of the prompts below. For a paired comparison, use fresh chats with the corresponding skill disabled and enabled, then open the linked answer key or test comparison. The [18 trigger cases](evals/trigger-cases.json) provide activation expectations for all three skills.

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
Review examples/foundry-test-demo/SimpleSavings.sol, examples/foundry-test-demo/WeakBaseline.t.sol, and examples/foundry-test-demo/HardenedSuite.t.sol.
Compare the suites and identify the highest-value next tests.
```

**Run the examples locally**

From the checkout root, choose a command. First runs download pinned dependencies.

| Example | Command | What you can verify |
| --- | --- | --- |
| Solidity · Node.js 24, npm and Foundry | `(cd examples/solidity-audit-demo && npm ci --ignore-scripts && npm test && npm run test:compat)` | Eight Forge tests exercise the vault and a separate ERC-1271 wallet. Check 0.8.24 and 0.9.0 compiler constraints and the actual upgrade comparison pair. |
| Anchor · stable Rust/Cargo, Anchor CLI 0.31.1, cargo-build-sbf 4.4.0 and Python 3.10+ with venv | `sh examples/anchor-migration-demo/run.sh && sh examples/anchor-migration-demo/check-v1.sh` | Four LiteSVM cases per build cover release, refund, surplus and transaction rollback. The 1.2.2 build uses the 0.31.1 client IDL. |
| Foundry testing · Foundry | `node examples/foundry-test-demo/event-regression.mjs` | Check [both suites and templates](examples/foundry-test-demo/README.md), five independent changes and a final run on restored fixtures. |

For actual skill selection, see the [Codex routing run and reproduction instructions](evals/README.md).

## Roadmap (v2.2+)

- `token-2022-security` — extension policy, transfer hooks, and CPI account validation.
- `erc4626-vault-auditor` — first-deposit inflation controls, share rounding, and solvency checks.
- `mev-slippage-guard` — transaction ordering, quote validity, and settlement bounds.

Star the repository or share feedback in [Discussions](https://github.com/fonecc/web3-agent-skills/discussions). For a PR, include a minimal fixture, clear trigger cases, and local validation results. [Contributing](CONTRIBUTING.md) · [MIT License](LICENSE)
