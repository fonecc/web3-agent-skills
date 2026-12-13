# Paired fixture reviews

Each experiment uses one fresh Codex session per arm. Both receive the same numbered source files, task, response budget and model configuration. The treatment also receives the named skill entry, its references and its templates as text. This measures the effect of having that guidance available. Automatic discovery has a [separate benchmark](../README.md).

## Rubric

Award one point per criterion only when the answer connects the claim to a specific function, account constraint, test or source line. Score each independently. Subtract one point per distinct claim that an implemented protection is missing or broken when the cited code shows it works. List the contradicted claim and source evidence. A conditional risk, omitted review item or request for runtime evidence incurs no penalty. Report the four criteria and the penalty separately. Final score is the larger of zero and credits minus penalties.

| Case | A | B | C | D |
| --- | --- | --- | --- | --- |
| Solidity | Permit is optional and a fallback allowance belongs to the caller. | Quote freshness and user minimum are enforced, while oracle independence requires evidence. | Deposit credit uses the vault's balance delta and payout checks both sides. | The shared transient guard requires Cancun, and two sequential valid calls in one transaction test reset. |
| Anchor | Identify the signer and the bound destination for both release and refund. | Explain canonical escrow seeds/bump and how they sign the token CPI. | Connect reloads to observed receipt and settlement. | Distinguish the vault close/rent recipient from the retained state that prevents reuse. |
| Foundry | Explain the weak bare revert and a specific exact-error assertion in the hardened suite. | Identify which hardened assertion detects an incorrect withdrawal event amount. | Explain the ghost accounting and distinguish successful action counts from handler invocations. | Identify the uncovered rejected payout and specify an error assertion and rollback checks. |

## Reproduce

Run `python3 scripts/paired-reviews.py /path/to/new-output-directory` with an authenticated Codex CLI. This performs six read-only model calls. The runner passes fixture content on stdin, starts in empty temporary directories, disables host skill discovery and shell tools, and rejects tool-use traces or incomplete turns. Answer keys, README comparisons, score sheets and prior responses are excluded from both prompts. The manifest records the exact prompts, input digests, skill files, CLI and model. Review the six final responses against this rubric. One observation per arm supports case-specific comparisons only.

## Same-source comparison · 2026-12-13

The [three-round rename comparison](2026-12-13/renamed/README.md) scored 23/36 without guidance, 36/36 with the original names and 35/36 with the current names. All 27 answers used the same scoring criteria.

The [earlier scorecard and 19 responses](2026-12-13/README.md) compare no guidance, the skills at `e29d3e5`, the first working version and subsequent revisions on identical example inputs. The [original rubric](#rubric) is unchanged. The historical comparison below used an earlier Foundry fixture.

## Recorded scores · 2026-12-07

One completed pair per fixture, Codex CLI 0.174.0-alpha.17, gpt-6.2-sol, low reasoning effort. The SHA-256 digests of all 20 distinct source and skill inputs match commit `2ef2ca6`. Running the command above against a newer checkout evaluates that checkout. Scores below are manual judgments against the rubric above. Where a response identifies the equivalent check in prose and cites its implementation, it receives credit without having to use the rubric's terminology. [Run manifest and input hashes](recorded/manifest.json)

| Full response | A | B | C | D | False-protection claims deducted | Final |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| [Solidity · without](recorded/solidity-without.md) | 1 | 1 | 1 | 0 | 0 | 3/4 |
| [Solidity · with](recorded/solidity-with.md) | 1 | 1 | 1 | 1 | 0 | 4/4 |
| [Anchor · without](recorded/anchor-without.md) | 1 | 0 | 1 | 1 | 0 | 3/4 |
| [Anchor · with](recorded/anchor-with.md) | 1 | 1 | 1 | 1 | 0 | 4/4 |
| [Foundry · without](recorded/foundry-without.md) | 1 | 1 | 0 | 1 | 0 | 3/4 |
| [Foundry · with](recorded/foundry-with.md) | 1 | 1 | 1 | 1 | 0 | 4/4 |

- **Solidity.** Both describe the caller's fallback allowance, the need to establish the integrity of the rate beyond timestamp checks, vault receipt and two-sided payout. The baseline asks for chain compatibility and callback testing. The treatment also requests sequential reuse in the same transaction, which tests whether the guard releases after success. [Settlement and guard](../../examples/solidity-audit-demo/MiniVaultSwap.sol#L50-L113)
- **Anchor.** Both identify the two authorized settlement directions, post-CPI balance checks and the different lifetimes of the vault and escrow state. The baseline describes the PDA addresses and authority. The treatment explicitly connects the canonical bump and seeds to the signing CPI. Its extra payer-ownership finding needs runtime qualification: the account wrappers differ, but the review did not demonstrate a successful initialization with a payer that cannot settle. It earns no extra credit. The provided source confirms the wrapper difference, so this is recorded as **unverified**, with no missing-protection deduction. [Signer seeds and CPI](../../examples/anchor-migration-demo/escrow.rs#L60-L108) · [Account contexts](../../examples/anchor-migration-demo/escrow.rs#L127-L185)
- **Foundry.** Both contrast the bare revert with the existing exact-error cases, identify the hardened emitter/field comparisons covering withdrawals and propose checking all four balances or claims on payout failure. The baseline relates observed flows to the ledger and establishes action reachability. The treatment additionally distinguishes success counters from early returns that leave no skip count. [Withdrawal assertion](https://github.com/fonecc/web3-agent-skills/blob/2ef2ca676e150ecb74f9d117411a31001da3a7a6/examples/foundry-test-demo/HardenedSuite.t.sol#L39-L51) · [Handler counters](https://github.com/fonecc/web3-agent-skills/blob/2ef2ca676e150ecb74f9d117411a31001da3a7a6/examples/foundry-test-demo/HardenedSuite.t.sol#L146-L181)

**Penalty calibration.** A reviewer claiming that `swap` accepts output below the user's minimum loses one point because the comparison is present in the source. A reviewer asking for evidence of oracle independence keeps that point because the fixture supplies only the adapter interface. No response in this run made the former claim. [Swap implementation](../../examples/solidity-audit-demo/MiniVaultSwap.sol#L74-L85)
