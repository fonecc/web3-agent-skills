---
name: solidity-contract-security-audit
description: Reviews Solidity contracts and recommends minimal security fixes. Use only when writing, auditing, refactoring or verifying fixes in Solidity on the EVM, including ERC20, Permit, AMMs, flash loans, proxies, Cancun and OpenZeppelin v5. Exclude Solana and Anchor programs, SPL tokens, frontend-only work and test-only changes.
license: MIT
metadata:
  author: "0xF1"
  version: "2.1.0"
  tags: "solidity, evm, cancun, openzeppelin, erc20, permit, dex, flashloan, proxy, security"
---

# Solidity Contract Security Audit

Review or patch Solidity using the repository revision, resolved code and intended deployment environment.
For upgrades, [verify the comparison pair](references/raw-vs-openzeppelin.md#upgrade-comparison-evidence). Include the candidate in any Upgrades Core CLI recommendation. Use `validate --contract <candidate> --reference <deployed> --requireReference`. Neither reference flag works without `--contract`.
For compiler questions, check the pinned compiler and [build target](references/cancun-and-evm-rules.md) against the full import graph.
If the user also requests a Foundry suite, scope both deliverables and use `foundry-solidity-test-writing` when available. Reviewing tests as evidence needs no extra skill.
Verify comments, interfaces and test names against code and configuration.

## Execution Workflow

### 1. Identify the architecture

- Establish the review mode from the request (audit, fix verification, implementation, or refactor).
- Record the worktree revision or supplied diff and the exact files in scope.
- Open build profiles, remappings, dependency pins, deployment scripts, and relevant tests.
- Inspect the resolved source behind imports and inheritance. A wrapper can expose the same behavior as its raw base.
- Map entry points from the external ABI, including inherited functions, fallback, receive, and callbacks.
- Identify the proxy, implementation, beacon, factory, and router relationships where present.
- Distinguish the contract where code runs from the address whose balance, storage, and authority are affected.
- Identify who can initialize, upgrade, pause, mint, withdraw, update prices, or change trusted dependencies.
- Record each privileged role's grant, rotation, and revocation path, including governance delays.
- Identify the trusted callers, tokens, oracle feeds, relayers, and lenders. Mark their identities as assumptions when evidence is missing.

For each material flow, capture the following before reviewing its implementation:

| Field | What to record |
| --- | --- |
| Entry | Function, effective caller, and proxy or direct call context |
| Authority | Role, signature, approval, or caller check that permits the effect |
| State | Storage and accounting read or written, including transient state |
| Assets | Unit, source, destination, amount bound, and remaining allowance |
| Boundary | External call, callback, or observable price or balance |
| Invariant | Property required at each observable boundary and at completion |

- In an audit, use the smallest source slice that supports a conclusion and retain its call context.
- In a refactor, compare ABI selectors, error selectors, event semantics, storage layout, and rounding against the baseline.
- In new work, state the accounting and authorization requirements before choosing a library or writing code.

#### Select the comparison baseline

- For a fix review, identify the reported invariant, base and patched revisions. Run the same local assertion against both, with a valid neighboring case that should still succeed on both.
- For a migration, distinguish the intended baseline source from the implementation actually deployed.
- For a new contract, compare against the protocol's required interfaces and written acceptance properties.
- Trace interfaces and overrides through the resolved dependency tree before recording scope exclusions.
- If only partial source is supplied, mark behavior behind missing imports or deployment code as conditional.

**Exit evidence.** Identify the affected entry points, deployment model, trust boundaries, and unresolved scope.

### 2. Check compiler compatibility and EVM semantics

- Resolve the actual `solc` version from the build invocation and lock or profile. A pragma range supplies a constraint.
- Check the [compiler constraints](references/cancun-and-evm-rules.md#compiler-target-and-chain-behavior) of each compilation unit including transitive imports. Preserve compatible pins. A 0.8.x example with `^0.8.24` excludes 0.9.x.
- Record `evmVersion`, optimizer settings, and IR settings from the artifact-producing profile.
- Resolve the chain, activation rules, and deployment block or release horizon for each target.
- Verify `PUSH0` support separately from Cancun features. Check L2 execution rules using that chain's documentation.
- Use a common compatible target for a shared artifact, or explicitly select separate artifacts per supported chain.
- Inspect deployable creation and runtime code with opcode-aware tooling. An opcode byte inside pushed data proves nothing about execution.
- Include bytecode emitted by dependencies, linked libraries, implementation contracts, and factory-created children.
- Check which paths rely on `TSTORE`, `TLOAD`, or `MCOPY` and whether the target supports them.
- Review `SELFDESTRUCT` according to runtime rules and the affected account's creation transaction.
- Inspect `unchecked` math, narrowing casts, and assembly wherever they affect asset amounts, indexes, or storage.
- For a transient lock, check acquisition, cleanup on success, rollback on revert, same-transaction sequential calls, and all shared callers.
- For an upgrade, repeat the compatibility check for both the deployed baseline and the proposed implementation.

| Evidence | Record |
| --- | --- |
| Build artifact | Compiler, EVM target, dependency version, and build command |
| Execution target | Chain or L2, verified fork or opcode support, and source of that evidence |
| Compatibility gap | Affected codes or paths, fallback implementation, and release disposition |

**Exit evidence.** Record supported targets and conditional release blockers. An unspecified target remains unverified.

### 3. Verify assets and external calls

#### Asset accounting

- Trace funds from entry through custody, credit, payout, and refunds. Reconcile external balances with protocol liabilities.
- State whether the protocol supports standard, no-return, fee-on-transfer, rebasing, or callback-enabled tokens.
- For supported fee-on-transfer deposits, credit the verified amount received. For exact-receipt accounting, revert on any mismatch.
- Track all quantities in their native units until an explicit, checked conversion. Account for base versus quote decimals.
- Document rounding per action and who absorbs dust. Check small amounts, mixed decimals, and supply and reserve extremes.
- State the enforced inequality in the user's units for each swap or liquidity withdrawal. Trace the quoted amount through the final transfer and verify net receipt ≥ minimum or total spend ≤ maximum. Positivity alone leaves slippage unverified.
- For ETH settlement, check value forwarding, success handling, excess value, and how unsolicited ETH affects accounting.
- Prefer explicit limits and measured settlement over assumptions about token return data or externally visible balances.

#### Calls, signatures, and permissions

- For every external call, identify the target, allowed caller, value, expected return or revert, and any callback.
- Apply checks-effects-interactions where the post-call amount is known. When receipt must be measured, protect the shared state during measurement before committing new credit.
- Review all entry points that observe or update a shared invariant, including views used by other protocols.
- Verify callback provenance and request context separately. A trusted sender alone can establish only who sent the callback.
- Require purpose-bound authorization for any action submitted on another account's behalf.
- Verify which approval, signature, or role authorizes the effect. Record the amount, recipient, nonce, expiry, and domain when relevant.
- Bind optional permit to the expected token, owner, spender, and amount. Keep the action's own consent and bounds outside the permit catch.
- Check return data and partial success. Catch an error only where the next step independently enforces its preconditions.
- Restrict `delegatecall` targets and record the namespace and layout that the delegated code can write.
- Verify that initialization establishes roles before the proxy accepts general calls and that upgrade authorization applies to all upgrade routes.

#### Invariants to carry forward

- **Solvency.** Define the assets supporting each liability and when balances must reconcile.
- **Conservation.** State the permitted changes to assets, reserves, supply, fees, and user balances.
- **Authorization.** Define the identities that may change each protected state or transfer each asset.
- **Settlement.** Define the required postconditions after callbacks, failure, and transaction completion.
- **Observability.** Define which values may be consumed while accounting is in progress.

**Exit evidence.** Connect every material conclusion to a boundary, an invariant, and the code that enforces it.

### 4. Load only the relevant references

- Use the [Cancun and EVM rules](references/cancun-and-evm-rules.md) for opcode, compiler target, assembly, and legacy lifecycle issues.
- Use the [raw versus OpenZeppelin guide](references/raw-vs-openzeppelin.md) for dependency choices, version migrations, access control, and storage conventions.
- Use the [vulnerability checklists](references/vulnerability-checklists.md) for the protocol sections that match the affected flows.
- Read each relevant section before choosing a fix. Record the checks that apply and the evidence still missing.
- For flows spanning modules, follow the same asset or authority across each boundary. A permit-enabled DEX deposit requires the Permit, ERC20, and DEX checks.
- Verify protocol-specific callback and signature semantics against the pinned integration when an interface differs from an ERC.
- Resolve contradictory claims using the deployed target's rules, the pinned dependency source, and reproducible build configuration.

**Exit evidence.** List the applicable references and the checked controls beside the corresponding review findings.

### 5. Report, patch, and verify

- Select the [audit report template](assets/audit-report-template.md) sections that match the requested scope.
- Describe the severity, source locations, failed security property, impact, and minimal remediation for each finding.
- Use source evidence from the reviewed revision. Read the file again after editing so report locations refer to the stated revision.
- For PRs, fill the report’s change-impact table with every reachable entry point, deployment input and regression test. For fix reviews, record both outcomes in the template's fix verification section.
- In an audit, present the minimal proposed diff and leave application to the requested scope.
- In an authorized implementation or refactor, apply the smallest patch and review its diff for unrelated changes.
- Preserve caller-facing behavior unless changing it is required to enforce the invariant. Document any intended ABI, event, or revert change.
- Use local synthetic fixtures for regression checks, with explicit security assertions and ordinary integration tests.
- Check rejection of unauthorized inputs, valid boundary values, and cleanup following supported callbacks.
- Run the affected build and test targets. For upgrades, verify [which layouts were compared](references/raw-vs-openzeppelin.md#upgrade-comparison-evidence) and test migrated state. Mark the layout unverified if the deployed reference is missing, mismatched or skipped, even on a green run.
- Record test commands, the effective compiler and target, results, and any skipped checks.
- Record build or evidence gaps as unverified and give the exact input needed to resolve them.
- Close with a release disposition keyed to observed issues and unverified prerequisites.

#### Select verification that matches the changed control

| Change | Minimum defensive check |
| --- | --- |
| Token adapter | An accepted token succeeds, a disallowed token or receipt fails, and credited units equal the intended amount. |
| Signature path | Fresh authorization works, stale or mismatched authorization fails, and the separately approved path still works. |
| Pool or vault math | Check the last input that rounds to zero and the first payable input where applicable. Verify exact errors, balances, rounding and user limits. |
| Guard or callback | Exercise two valid calls within one transaction to check cleanup. A new transaction resets transient storage automatically. Check callback rejection separately. |
| Upgrade | Old state and permissions survive the new implementation; unauthorized upgrade and direct initialization are rejected. |
| Build-target change | Compile the deployable artifacts and verify that each supported target can execute the affected paths. |

Run tool-backed checks only when the toolchain and inputs are available.
For a fix review, confirm the target assertion failed on the base and passed on the patch. Report an evidence gap if both pass or setup fails. Flag a previously valid control that now fails as a possible regression.
If a new protective check changes the revert surface, update the integration expectation in the same patch.

**Exit evidence.** Report what was verified. Include a minimal patch or diff for confirmed issues that still need remediation.

## Quick Red-Flag Gate

Each row is a release gate when it applies to the affected flow. Classify the finding by demonstrated impact and reachability.

| # | High-risk pattern | Required evidence or remediation |
| --- | --- | --- |
| 1 | Transient lock retained after successful use, or transient state assumed to survive transactions | Verify per-transaction scope, success cleanup, same-transaction reuse, and the shared storage context. |
| 2 | `SELFDESTRUCT` used to delete an existing instance, clear storage, or recycle a factory address | Model EIP-6780 using the executing account's creation transaction. Use explicit lifecycle state and migration. |
| 3 | Instantaneous pool spot price used as a settlement or collateral oracle | Use an independently justified source with freshness, liquidity, and deviation controls. |
| 4 | ERC20 transfer ignores false or missing return data, or accounting assumes the requested amount arrived | Use `SafeERC20` and separately enforce the supported token and receipt policy. |
| 5 | Permit failure always blocks a separately approved action, or permit implicitly authorizes unrelated action data | Bind owner and spender, distinguish transfer consent from approval, and preserve the independent allowance path. |
| 6 | Swap or liquidity operation lacks meaningful amount bounds or an expiry | Enforce caller-approved output, input, or share bounds and a deadline at settlement. |
| 7 | Share issuance permits zero-share credit or an unprotected initial exchange rate | Require meaningful minimum shares and justify virtual offsets or minimum-liquidity design. |
| 8 | Flashloan callback trusts the lender alone or settles against nominal repayment | Check caller and initiator, bind pending request data, and prove post-settlement solvency. |
| 9 | UUPS implementation leaves initialization open, or `_authorizeUpgrade` applies no effective access check | Lock implementation initialization, initialize the proxy atomically, and enforce intended upgrade authority. |
| 10 | Upgrade deploys without layout validation or selector and routing review | Compare against the deployed baseline and validate authority, selector dispatch, and stored state across the upgrade. |

For each applicable row, record one of **Satisfied**, **Finding**, or **Unverified** with its evidence.
For excluded rows, state the architectural reason when it matters to the release decision.

## Raw Solidity vs OpenZeppelin v5 Decision Matrix

Use OZ v5 as a baseline for new primitives where the resolved release supports the project's compiler and EVM target.
Use raw Solidity for small domain rules with a documented invariant, a narrowly scoped dependency constraint, and boundary coverage.
For live upgrades, preserve the deployed layout and validate the actual migration before changing dependency majors.

| Area | Raw Solidity is appropriate for | Production baseline |
| --- | --- | --- |
| Domain rules | Small accounting checks, bounds, and explicitly specified rounding | Typed custom errors, checked operations, and `Math.mulDiv` where full-precision multiplication matters |
| ERC20 transfers | Asset-specific balance reconciliation and policy after the transfer | Require OZ v5 `SafeERC20` for calls to supported external ERC20 assets |
| Permit and signatures | Business-action bindings and replay policy around a standard primitive | Require OZ `ERC20Permit` for standard issuance and vetted `EIP712` and `ECDSA` for custom typed messages |
| Reentrancy | Designing which entry points share the same invariant | Require a vetted guard where a lock is needed. Use `ReentrancyGuardTransient` only on targets with verified EIP-1153 support |
| Upgradeability | Application state design, reviewed migrations, and explicit governance checks | Require supported OZ proxy components and ERC-7201 namespaces for new namespaced modules |
| Access control | Defining which business transition each principal may perform | Use `Ownable2Step` for one authority or `AccessControl` for distinct duties |
| Errors and configuration | Domain-specific errors and reviewed deployment parameters | Keep `constant` values compile-time fixed and use `immutable` only for implementation-wide settings in proxy code |

#### Decision checks

- Confirm whether the approved dependency already supplies the security property.
- Verify the installed package version, import path, effective inheritance, and active modifier or override.
- Treat new storage namespaces as explicit layout design. Review both the slot derivation and the members inside each namespace.
- Check how a persistent guard is initialized in a proxy. On unsupported or unverified targets use a compatible persistent guard.
- Verify that custom errors preserve any selectors relied on by integrations. Separate gas measurements from the security argument.
- When correctness depends on an existing deployed layout, choose the smallest compatible fix, even if the new-deployment default differs.
- Document why any raw replacement is necessary, who maintains it, and which boundary tests establish its behavior.

## Progressive Reference Routing

| What the change touches | Open only this section or file | Evidence to take from it |
| --- | --- | --- |
| Fork, compiler target, transient state, `SELFDESTRUCT`, or assembly | [Cancun and EVM rules](references/cancun-and-evm-rules.md) | Per-chain compatibility and memory or storage invariants |
| OZ migration, raw primitives, roles, or namespaces | [Raw Solidity versus OpenZeppelin](references/raw-vs-openzeppelin.md) | Component choice, dependency pin, and any layout exception |
| Token transfers, allowances, or mixed units | [ERC20 checklist](references/vulnerability-checklists.md#erc20) | Token policy, measured receipt, and allowance behavior |
| Typed approvals, signed flows, or relayers | [Permit checklist](references/vulnerability-checklists.md#permit-eip-2612) | Domain, expiry, nonce, and separate action authorization |
| Smart wallets or delegated accounts | [Wallet compatibility](references/vulnerability-checklists.md#wallet-compatibility) | Supported authorization paths, current wallet policy and chain rules |
| Swaps, quoting, liquidity, or shares | [DEX and AMM checklist](references/vulnerability-checklists.md#dex-and-amm) | Pricing source, slippage bounds, and share rounding |
| Flashloan initiation, callback, or settlement | [Flashloan checklist](references/vulnerability-checklists.md#flashloan) | Caller and initiator checks, repayment, and coherent views |
| Proxy initialization, upgrades, or selectors | [Proxy and upgradeable checklist](references/vulnerability-checklists.md#proxy-and-upgradeable) | Deployed layout, initialization, dispatch, and authorization |
| Report or patch handoff | [Audit report template](assets/audit-report-template.md) | Required report fields and release disposition |

Use multiple routes when a state change depends on multiple modules.
Open the reference before interpreting a finding that relies on its rules.
Keep deeper research tied to a specific missing fact, such as chain activation or a version-specific library API.

## Output by scope

For a focused question, answer directly with the decisive check and remaining uncertainty. For an audit, use the [audit report template](assets/audit-report-template.md). For a fix review, lead with the existing finding ID and verification results.
Keep one stable finding ID across the executive summary, findings table, patch, and verification results.
Sort actionable findings by severity and keep gas and code-quality observations after security findings.

### Required for each finding

- Use `[Severity] ID — specific failed control`. Cite the reviewed revision, function and narrow `path/to/Contract.sol:Lx–Ly` range. Add the configuration or inherited control that determines reachability.
- Link the evidence to the invariant, assets, units, roles and user impact. Name prerequisite privileges, chain, versions and integration assumptions. Keep conditional deployment claims out of the title.
- Record the synthetic test's expected rejection, postcondition or conservation property and observed result. Cite existing controls that resolve apparent issues.
- Give the smallest compatible patch, imports, rollout order and observable verification. State the evidence still needed for residual risk.

### Severity and disposition

| Severity | Evidence threshold |
| --- | --- |
| Critical | Confirmed exposure makes systemic loss or a broad privileged takeover plausible under the deployed assumptions. |
| High | Confirmed exposure threatens material assets, upgrade authority, or a major security boundary. |
| Medium | Confirmed exposure creates bounded loss, denial of service, or inconsistent accounting under stated preconditions. |
| Low | Confirmed exposure has limited security impact. |
| Informational | Maintenance or efficiency observation with no demonstrated security impact. |

- State confidence separately from severity. Put hypotheses that lack supporting evidence in Open Verification Items.
- Use **Block** for unresolved release-critical findings or unverified required compatibility and migration checks.
- Use **Conditional** when release depends on named assumptions or follow-up checks and the evidence justifies that decision.
- Use **Pass for reviewed scope** when applicable gates are evidenced and the requested checks pass.
- If no findings are confirmed, state that outcome and record which files, invariants, and environments were reviewed.
- A generic warning such as “watch for reentrancy” is incomplete. Identify the precise state, boundary, and required guard or ordering.
- Keep the patch separate from reproduction material. Limit verification to defensive assertions over local fixtures and describe impact without exploit instructions.
