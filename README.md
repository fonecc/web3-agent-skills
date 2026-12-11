# web3-agent-skills

[简体中文](README.zh-CN.md)

Battle-tested Web3 smart contract auditing, EVM-to-Solana Anchor migration, and Foundry testing skills for AI coding agents.

[![Claude Code, Cursor, Codex, Antigravity, Agent Skills Standard, MIT License](assets/compatibility.svg)](https://github.com/vercel-labs/skills/blob/main/docs/agents.md)

## Quick start

1. **Install** from your project root. Include `foundry-test-patterns` if prompted.

   ```sh
   npx skills add fonecc/web3-agent-skills
   ```

2. **Ask in a new agent chat** “Use foundry-test-patterns to assert that `vault.withdraw(0)` reverts with `SimpleSavings.ZeroAmount()` from the vault.”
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

Both reviews asked for quote-boundary tests. The second named mixed token decimals and dust. The fixture always returns a rate of `2e18`, so it never exercises a positive input whose calculated output rounds down to zero. [Without Skill](evals/paired/solidity-2026-12-07/solidity-without.md) · [With Skill](evals/paired/solidity-2026-12-07/solidity-with.md) · [Prompt and hashes](evals/paired/solidity-2026-12-07/manifest.json) · [Fixture rate](examples/solidity-audit-demo/test/MiniVaultSwap.t.sol#L24-L33) · [Zero-output check](examples/solidity-audit-demo/MiniVaultSwap.sol#L80-L81)

## Progressive Disclosure

```mermaid
flowchart LR
    M["Metadata · approximately 100 tokens per skill"] -->|Matching task| S["SKILL.md · approximately 300 lines"]
    S -->|As needed| R["references/ and assets/"]
```

Discovery reads the name and description. A matching skill loads its entry point, and the agent opens only references and templates relevant to the task. The three skill entry points span 258–259 body lines. [Agent Skills specification](https://agentskills.io/specification)

## Try It on Built-in Benchmarks

The installer copies skills into your project. The example source files live in this repository. From a directory where you keep projects, create a separate checkout and install its skills locally.

```sh
git clone https://github.com/fonecc/web3-agent-skills.git
cd web3-agent-skills
npx skills add ./
```

**First demo · catch a wrong event amount**

With Node.js 24, Git and Foundry 1.7.1 installed, run this from the checkout root. All 12 original tests pass. The runner prints successful transitions and skips for each handler selector across 1,024 calls. Change only the logged amount in a temporary copy and both weak tests still pass, while the hardened withdrawal test reports the exact mismatch.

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
| Solidity · Node.js 24, npm and Foundry | `(cd examples/solidity-audit-demo && npm ci && npm test)` | Six checks cover allowance fallback, quote bounds, exact deposits, sequential calls and short payouts through both withdrawal and swap. |
| Anchor · stable Rust/Cargo, Anchor CLI 0.31.1, cargo-build-sbf 4.4.0 and Python 3.10+ with venv | `sh examples/anchor-migration-demo/run.sh` | Host serialization, SBF build, generated IDL checks and signed local release/refund transactions with SPL Token and rent assertions. |
| Foundry testing · Foundry | Follow the [two-suite comparison](examples/foundry-test-demo/README.md). | Baseline and hardened suites on the same savings contract. |

For actual skill selection, see the [Codex routing run and reproduction instructions](evals/README.md).

## Roadmap (v1.1+)

- `token-2022-security` — extension policy, transfer hooks, and CPI account validation.
- `erc4626-vault-auditor` — first-deposit inflation controls, share rounding, and solvency checks.
- `mev-slippage-guard` — transaction ordering, quote validity, and settlement bounds.

Star the repository to follow releases. Open a PR with a minimal fixture, clear trigger cases, and local validation results. [Contributing](CONTRIBUTING.md) · [MIT License](LICENSE)
