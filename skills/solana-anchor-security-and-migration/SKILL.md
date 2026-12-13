---
name: solana-anchor-security-and-migration
description: Scopes and performs Solana Anchor security reviews and designs Anchor Rust programs. Use when reviewing Anchor instructions, signer or PDA constraints, designing SPL Token or Token-2022 integrations with transfer hooks and remaining_accounts, validating CPIs, migrating accounts, or porting EVM contracts to Anchor. Applies at initial review intake before requesting missing source. Covers standalone Solana projects without an EVM component.
license: MIT
metadata:
  author: "0xF1"
  version: "2.0.0"
  tags: "solana, anchor, rust, migration, evm, pda, cpi, token-2022, security"
---

# Solana Anchor Security and Migration

Start with the observable behavior of the EVM source or the intended Anchor instruction.
If a review lacks source, explain which role or relationship needs evidence. Request the handler, account context and any initializer or signing CPI that establishes it. Defer findings until that evidence is available.
Model data locations, explicit accounts, and authorization before generating Rust.
Read the resolved versions of Anchor, Anchor SPL, the Solana toolchain, and any external program interfaces before choosing APIs.

## EVM → Solana Mental Model Translation Table

| EVM concept | Anchor design | Review trap |
| --- | --- | --- |
| `mapping(K => V)` | For independently addressed entries, derive one PDA per stable key tuple and store each value in an account. | Derivation only computes an address. Record creation, expected owner, Borsh layout, and uniqueness separately. Use bounded collections only when shared writes are acceptable. |
| `msg.sender` | Declare a `Signer<'info>` for each required principal or use a validated PDA signer in CPI. | A required signature proves authorization of the instruction by that account. Also bind its key to the relevant role or state. Fee payer and actor may differ. |
| Contract `storage` | Store state in explicitly passed data accounts with a byte budget and rent-exempt funding. | Runtime owner, stored authority, and PDA derivation describe separate properties. Space is fixed per allocation and resizing is an explicit transition. |
| `require` and modifiers | Encode identity and relationship checks in `#[account(...)]` constraints and business invariants with `require!` and typed errors. | `mut` controls write access. Pair it with identity or relationship checks where the account is authoritative. |
| External contract call | Supply a verified executable program and minimal accounts through CPI. Reload deserialized state after CPI when you need the updated values. | A successful CPI does not refresh cached Anchor fields or prove settlement. Validate signer scope and the postcondition. |
| ERC20 contract and user balances | Represent each asset with an SPL Token or Token-2022 mint and hold balances in token accounts, often ATAs. | Bind mint, token program, and account authority separately. ATA derivation depends on the selected token program. |
| Contract constructor | Use a dedicated initialization instruction with authorized payer and initial authority, or deploy a program separately from its data. | Deployment alone creates no business state. A shared initializer needs an explicit authority policy. |
| Contract-level upgrade | Record loader, deployed program ID, upgrade authority, IDL changes, and data migration. | A program upgrade can retain the same addressing while existing accounts preserve their old byte layouts. |
| ETH accounting | Use lamports with explicit account ownership and the applicable system transfer or program-owned balance rules. | Distinguish lamports from token base units. Preserve rent-exempt funding on live data accounts. |
| Revert and events | Return typed errors and verify atomic state outcomes in the transaction. | A caller can observe logs from a failed transaction. Confirm transaction status and ledger changes before consuming events. |

### Separate four account properties

- **Address** establishes which account the instruction may use.
- **Runtime owner** establishes which program controls the account data.
- **Application authority** establishes which user, governance actor, delegate, or PDA the protocol trusts for the operation.
- **Effective privileges** establish whether the account must be a signer or writable in the active instruction.

For token accounts also record the mint and the chosen token program.
For PDAs record the deriving program ID and who can supply signature privilege for that address.
For upgradeable programs record the expected upgrade authority or immutable deployment status.

### Preserve behavior across the change

- Write the old entry point, target instruction, required authority, state transition, and emitted outputs.
- Trace balances, allowances, roles, and claims from the EVM model into explicit accounts and program boundaries.
- Name any semantic difference that needs a design decision, such as a fee-on-transfer assumption, permit authorization, or a non-enumerable index.
- Keep raw quantities in base units until a named conversion with documented rounding.
- Treat input account lists as externally supplied, including accounts auto-populated by a client or IDL.
- Identify concurrency effects of sharding per user or per object. Shared mutable state can serialize otherwise independent activity.

### Choose account boundaries by access pattern

| State pattern | Starting design | Review question |
| --- | --- | --- |
| Per-user or per-position entries | PDA per bounded key tuple | Can each instruction prove both the entry's identity and the principal allowed to change it? |
| Enumerable collection | Separate bounded index or a derived off-chain view | Which on-chain operation actually needs enumeration and who maintains its consistency? |
| Shared custody | Token account controlled by a vault authority PDA | Which ledger backs each claim and which instructions may change custody? |
| Global configuration | Small program-owned account with separately governed updates | Can routine users operate without taking a write lock on configuration? |
| Once-only entitlement | Durable status account or explicit lifecycle registry | Does closing unrelated state preserve the entitlement's consumed status? |

Distinguish address derivation from creation when migrating empty or default EVM mapping entries.
Define the expected program behavior for a missing account and choose explicit initialization authority.

## 5-Step Migration & Review Workflow

### 1. Decompose state and calculate account space

- Record the source revision, in-scope instructions, target cluster, program ID, build profile, and toolchain pins.
- Inventory each state field and its lifecycle. Separate global configuration, per-entity state, authorities, and asset custody.
- Identify accounts written on every transaction. Give hot, independent state separate accounts where it preserves invariants.
- For account state under standard Anchor serialization, calculate the maximum serialized data with `InitSpace` or a hand calculation.
- Add the default 8-byte discriminator for these examples. For versions with custom discriminators, use the actual configured length.
- Budget each `String` and `Vec` with a 4-byte length prefix. Bound strings by UTF-8 bytes and vectors by element count.
- For variable-size nested types, budget each level and enforce each application bound when writing.
- Account for the one-byte tag of Borsh options and enums and their largest relevant payloads.
- For zero-copy accounts, budget the actual fixed C layout and discriminator using the pinned representation.
- For Token-2022 accounts, derive space from the required extensions. Use the selected token program's layout.
- Record the payer, rent-exempt minimum at allocation, funding on growth, and authorized close recipient.
- For reallocation, cap per-change growth and the resulting size. Review zeroing, funding, and the authority for resize.
- For existing accounts, describe length or version checks, migration order, and compatibility with older clients.

**Exit evidence.** Include a byte calculation, owner, payer, lifecycle, and write-frequency note for each account.

### 2. Specify PDA addressing and canonical bump rules

- Define a stable namespace prefix and a version where the address schema may evolve.
- Choose the stable authority key or business key tuple that represents identity. Treat authority rotation as a separate design choice.
- Use fixed-width bytes for keys and numbers with explicit byte order. If arbitrary variable-width values are needed, encode them unambiguously before deriving a fixed-length seed.
- Write the seed order, encoding, and deriving program ID in the architecture matrix.
- Derive canonical addresses on-chain using `seeds = [...]` and bare `bump` where applicable.
- At creation, persist `ctx.bumps.<account>` if later logic uses a stored bump. Keep it immutable unless a reviewed migration replaces the identity.
- With checked canonical constraints use the bump derived by Anchor. Before trusting a stored legacy bump, establish canonical initialization and authenticated state.
- Use the exact same seed tuple for creation, later access, and CPI signing. Compare client derivation with the on-chain rule.
- For PDAs belonging to another program, validate with that program's ID and account ownership rules. Your program can sign only for PDAs it derives.
- Determine whether a closed logical key may be recreated. Store a durable claim or tombstone if the business action is one-time.

**Exit evidence.** Record the PDA schema, its version, canonical bump source, and expected lifecycle of each identity.

### 3. Derive account constraints and the permission matrix

- List every account expected by the instruction, including sysvars, programs, and any optional accounts.
- Use `Signer<'info>` for a required signer and bind that key with `has_one`, `address`, `seeds`, or another trusted relation as appropriate.
- Use typed `Account<'info, T>` or `AccountLoader<'info, T>` for program state. Verify identity independently of compatible owner and type.
- Use typed `Program<'info, T>` or a reviewed `Interface<'info, T>` for CPI targets. Bind interface choices to configured identities.
- For accounts requiring unchecked wrappers, write `/// CHECK:` with the actual on-chain checks and the purpose of the account.
- Separate ownership of a token account by a runtime program from its token authority stored in account data.
- For each writable role, state why a write is needed and which other entries may alias it.
- Enforce distinct keys for roles whose simultaneous use would break accounting. Include dynamic accounts in the alias review.
- Constrain close recipients and ensure outstanding claims or liabilities are settled before close.
- Prefer one-time `init` for new state. Use `init_if_needed` only when existing-state behavior and authorization are explicit and safe.
- Keep administrative actions and signer groups tied to trusted configuration, including rotation and upgrade decisions.
- Provide an error code for account relationships or invariants that callers need to diagnose.

**Exit evidence.** Every sensitive effect has an explicit signer or authority and a validated account identity.

### 4. Review CPI boundaries, state consistency, and callback behavior

- Record the exact invoked program ID or resolved interface policy and the operation being invoked.
- Enumerate ordered accounts, signer bits, and writable bits at each boundary. Forward only the privileges required by the callee.
- Derive PDA signer seeds from validated accounts or trusted state and the canonical bump.
- Validate which token program owns the mint and both token accounts, as well as mint, token authority, and recipient relationships.
- Reject unexpected `remaining_accounts`. For each supported dynamic schema, validate length, order, exact keys, owners, types, privileges, and aliases.
- Keep token extension policy explicit. Verify fee, hook, delegate, CPI guard, freeze, and account size requirements where relevant.
- Evaluate which application state is coherent before and after the CPI, including behavior if the operation returns an error.
- Use the pinned runtime's reentrancy rules. Solana rejects indirect program reentry and permits direct self-invocation subject to runtime limits.
- Review intentional self-CPI and external hook boundaries independently. Keep in-flight state explicit and ensure completion can happen only once as applicable.
- Anchor commonly serializes program state on instruction exit. Establish whether a CPI needs state visible before that point and design the state transition accordingly.
- Release borrowed account data, including `AccountLoader` guards, before CPI when the callee must access it.
- Reload affected deserialized accounts after CPI, then enforce observed deltas, slippage, fees, and conservation before recording new credit.

### Record invocation evidence

| Boundary | Record before calling | Check on return |
| --- | --- | --- |
| System or token program | Exact program, source authority, recipient, amount, and selected mint where applicable | Lamport or token balance movement in the intended accounts |
| Program-owned PDA signs | Deriving program, complete tuple, expected address, and affected instruction | Intended operation completed and any pending state is cleared |
| Third-party protocol | Program ID, governed configuration, account roles, and forwarded privileges | Expected state transition and any fee or exposure limit |
| Extension or hook | Accepted mint settings, resolved additional accounts, and privilege ceiling | Net receipt, extension-specific effects, and invariants used for credit |

Use checked deltas where balance changes can affect user claims.
Settle against refreshed state and define what happens if the user's lower or upper bound is missed.

**Exit evidence.** Record the target, forwarded capabilities, refresh points, and settlement assertion for each invocation.

### 5. Verify boundaries and hand off the implementation

- Run a host check and the SBF build with the pinned toolchain. The SBF result is needed for stack and deployment compatibility claims.
- Execute local transaction tests with isolated fixtures and observable account postconditions.
- Test normal initialization, authorization, settlement, close, and any supported migration path.
- Derive rejection cases from the account matrix. Change one role, owner, discriminator, alias or address at a time. For a wrong role, sign with the wrong principal so the transaction reaches the program.
- Check unsupported token program, mint mismatch, unapproved extensions, malformed dynamic metadata, and unexpected account privileges.
- Assert max-capacity serialization, repeated valid operations, bounded growth, rent behavior, and rollback of partial transitions.
- For each settlement direction, verify rejection and rollback before retrying a valid transfer. Check net movements and claims in base units. See [transaction evidence](references/pda-and-cpi-security.md#transaction-evidence).
- Measure compute, stack warnings, and transaction account limits under realistic worst-case inputs on the target build.
- Compare instructions built from the generated IDL with a known-good transaction before key merging. Verify account order, signer/writable flags and instruction data for each settlement direction.
- Record command, target version, observed outcome, and evidence for each gate. Mark unavailable source, tools, or execution evidence as unverified.

### Match the check to the claim

| Change | Minimum evidence |
| --- | --- |
| New or changed PDA | Client and on-chain derivation agree, every use validates the same tuple, and state creation sets canonical metadata. |
| Account layout change | Exact byte budget, migration or backwards compatibility, and boundaries tested at the maximum valid size. |
| New CPI | Program ID, ordered account metas, authorized signer, and observed post-call settlement. |
| New Token-2022 acceptance | Extension and fee policy, per-account owner binding, and deterministic behavior for supported and rejected configurations. |
| New close or reuse path | Authorized recipient, settled liabilities, invalid old state, and documented recreation policy. |
| New error or unsupported mode | Clear rejection with no material state change and evidence from the pinned build. |

## Top-10 Fatal Pitfalls Quick Gate

Use the [Anchor top ten pitfalls](references/anchor-top-10-pitfalls.md) for the observed pattern.
Classify each applicable row as **Satisfied**, **Finding**, or **Unverified** using repository or local test evidence.

| # | Gate | Required evidence |
| --- | --- | --- |
| 1 | Missing signer or owner check | Required signer linked to the intended role, plus runtime owner, account type, and identity checks. |
| 2 | Stale data after CPI | Reload deserialized accounts read after external changes and verify the actual result. |
| 3 | `init_if_needed` resets existing authority | Use authorization-bound initialization and explicit existing-state and recreation behavior. |
| 4 | Duplicate mutable accounts | Enforce key separation for semantically distinct roles, including forwarded accounts. |
| 5 | Arbitrary CPI program substitution | Pin or verify the program ID and executable identity before forwarding privileges. |
| 6 | Unsafe account closing | Use typed close semantics, bind proceeds, settle liabilities, and enforce a reuse policy. |
| 7 | Unchecked arithmetic or precision loss | Use checked operations and conversions, intermediate widths, and explicit rounding. |
| 8 | Invalid rent, space, or realloc budget | Count serialized maxima and discriminator, fund rent exemption, and bound growth. |
| 9 | Non-canonical PDA bump | Enforce canonical derivation and document how any stored bump was established. |
| 10 | Stack and compute exhaustion | Verify SBF frames and measured CU. Box suitable accounts or redesign with bounded zero-copy state. |

An account passing a single gate can still fail a different gate.
Report unverified deployment prerequisites as release blockers when they protect authority, custody, or settlement.
When an item is outside scope, state the architectural reason where that decision affects readiness.

### Evidence standards

- Prefer a concrete source location and exact enabled constraint over a comment or client-side assumption.
- Check the installed Anchor codegen controls when relying on version-dependent duplicate-account handling or initialization behavior.
- When account wrappers differ across instructions, trace which accounts can complete the earlier step, including creation, funding and CPI requirements. A wrapper difference alone leaves runtime impact **Unverified**. Confirm a finding only with a reachable sequence supported by pinned source or a local transaction.
- Record account layouts, program IDs, and runtime feature assumptions beside any conclusion that depends on them.
- If only part of an instruction is visible, identify the missing account context or handler and keep the result conditional.

## Progressive Reference Routing

| Trigger | Read | Extract |
| --- | --- | --- |
| Account type, authority, alias, or lifecycle review | [Anchor top ten pitfalls](references/anchor-top-10-pitfalls.md) | The relevant gate, minimal secure pattern, and verification property |
| Namespace, seed encoding, bump, or PDA signing | [PDA and CPI security](references/pda-and-cpi-security.md) | Address derivation rules and the exact signed tuple |
| External token or custom program integration | [PDA and CPI security](references/pda-and-cpi-security.md) | Target identity, ordered accounts, privileges, and expected settlement |
| Token-2022 extensions or dynamic account lists | [PDA and CPI security](references/pda-and-cpi-security.md) | Extension policy, additional account validation, and observed receipt |
| Resize, close, arithmetic, stack, or compute changes | [Anchor top ten pitfalls](references/anchor-top-10-pitfalls.md) | Bounds, lifecycle rules, and version-specific checks |
| Migration or review handoff | [Migration checklist template](assets/migration-checklist-template.md) | First-output matrix, instruction mapping, and evidence fields |

Read only the sections triggered by the active instruction and its dependencies.
A CPI involving dynamically supplied account data usually needs both references.
Resolve version-dependent behavior from the pinned source and verify it in the target build.

## Output by scope

For a focused question, answer directly with the affected roles and evidence. For a migration, implementation or full review, start with the **Account Architecture Matrix** from the [migration checklist template](assets/migration-checklist-template.md).
Place code, patch diffs, and proposed account changes after the matrix.
Cover every instruction in scope and mark missing evidence inline.

| Required matrix field | Expected value |
| --- | --- |
| Account name and type | Instruction-local role and concrete Anchor wrapper or external account type |
| Owner and authority | Runtime owner and separately the application authorization or token authority |
| Seeds and bump | Ordered domain and key encoding, deriving program ID, canonical bump source, or explicit absence |
| Signer and mut | Required effective flags and the caller or PDA supplying authorization |
| Space | Byte formula and maximum allocation, or the versioned external token layout |
| Relationships | Key, identity, mint, owner, data type, recipient, and alias checks that apply |

### After the matrix

1. Map each source behavior to an instruction. For each settlement branch name the required signer, destination authority and amount, including any surplus. Identify intended semantic changes.
2. Show PDA and byte-budget calculations when a row needs more than the compact matrix allows.
3. List CPI program IDs, required privileges, token policies, and observed settlement constraints.
4. Provide the Anchor code for implementation mode or the smallest security remediation diff for review mode.
5. Check the local verification evidence and finish with unresolved prerequisites and a release decision.

### Adjust for the request mode

- **Migration.** Show where each source behavior lands and how its account graph, authorities, and units were chosen. Identify account migrations and client adjustments separately.
- **Implementation.** Specify account contexts and constrained instruction logic. Preserve any integration behavior documented in the request.
- **Audit.** Cite repository-relative source lines for each confirmed finding, describe the breached invariant and impact at the trust boundary, and propose the minimal fix.
- **Design-only review.** List evidence gaps and conditional risks. Use exact findings, line references, and diffs when the corresponding source exists.

### Verification handoff

- Use concise status values for architecture and CPI checks.
- Separate observed outcomes from proposed assertions and unrun commands.
- For source findings, link the code location, affected account row, severity rationale, and remediation.
- Use defensive local checks for valid and rejected states, reimbursement, rollback, and bounded use of privileges.
- If release evidence is absent, specify the missing configuration, build artifact, account sample, or local test needed.
- Keep the matrix consistent with the final Rust, IDL, and tests. Update it when the implementation changes an account role.

### Document rollout dependencies

- Identify who creates and funds new accounts and which authority owns the deployment and initialization steps.
- For a live program upgrade, record per-account migration state and any period when old and new layouts coexist.
- Record the client or IDL changes needed to supply the new account graph and enforce transaction status handling.
- For externally controlled mints or programs, record the configuration changes that require another maintainer review.
- If the chosen design partitions state differently, identify how existing claims, balances, and authority are reconciled.

### Release disposition

- **Block** if a required identity, authority, settlement invariant, or release-critical runtime prerequisite remains unresolved.
- **Conditional** if approved dependencies and a bounded follow-up check are explicitly identified.
- **Pass for reviewed scope** if applicable checks are supported by the stated evidence.
- Report verification scope and limits with the disposition.
