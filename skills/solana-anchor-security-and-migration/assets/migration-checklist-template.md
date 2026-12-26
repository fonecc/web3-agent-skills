# EVM to Anchor Migration and Review

## Account Architecture Matrix

| Instruction | Account name | Anchor type | Runtime owner and app authority | Ordered seeds and bump | Signer / Mut | Space calculation in bytes | Relationship and alias policy |
| --- | --- | --- | --- | --- | --- | --- | --- |
| [instruction] | [account] | [wrapper and state] | [runtime program and authority] | [deriving ID, tuple, canonical bump source] | [required flags and signer source] | [discriminator + field formula, maximum, or external layout] | [role, exact key, mint, owner, allowed aliases] |

- **Scope and revision** — [source revision, relevant paths, deployment status, mode]
- **Solana and Anchor profile** — [target cluster, program ID, Anchor and Anchor SPL versions, SBF toolchain, build profile]
- **Governance and custody** — [program upgrade authority, application authority, vault authority, and token policy]

## Instruction Mapping

| EVM behavior | Proposed Anchor instruction | Preconditions and principal | Preserved behavior and units | Design change, benefit and cost | Verification |
| --- | --- | --- | --- | --- | --- |
| [function or flow] | [instruction] | [authorization and required accounts] | [state, settlement, errors or events] | [account graph, client or IDL adjustment, tradeoff] | [comparison and evidence] |

### Client and indexer compatibility

| Instruction and direction | Generated IDL or client version | Independent expected instruction | Local transaction evidence |
| --- | --- | --- | --- |
| [entry point and branch] | [program ID, discriminator, typed arguments] | [ordered account keys and signer/writable flags before message compilation, encoded data] | [signers, destination, postconditions and result] |

| EVM event and fields | Anchor event or successful instruction | How the consumer recovers each field | Consumer change or open gap |
| --- | --- | --- | --- |
| [event signature] | [event or instruction and state transition] | [authority, units and observed amount including fees or surplus] | [decoder, version, and test evidence] |

Record any account-wrapper difference separately from its runtime impact. Identify which payer and owner types were actually tested and which still need a transaction fixture.

## PDA Seeds

| Account | Domain and version | Seed components and encoding | Deriving program ID | Canonical bump source | Lifecycle and closure |
| --- | --- | --- | --- | --- | --- |
| [account] | [fixed prefix] | [ordered key bytes and integer encoding] | [program ID] | [derive, saved after canonical initialization, or N/A] | [init authorization, rotation, close, and reuse] |

## Space and Rent Budget

| Account | Discriminator | Fixed fields | Dynamic maxima and prefixes | Maximum bytes | Funding, realloc, and close policy |
| --- | --- | --- | --- | --- | --- |
| [account] | [actual bytes or external layout] | [sum with units] | [per-field upper bound] | [payload subtotal + discriminator = allocation, checked against source or serialization] | [payer, rent calculation, growth cap, zeroing, recipient] |

## CPI Dependencies and Settlement

Use separate rows for funding and each settlement direction. Reuse a source citation when several directions share the same refresh and checks.

| Instruction and phase | Verified CPI program and operation | Ordered accounts and privileges | Signer seeds or signer account | Dynamic account or extension policy | Accounts reloaded or reborrowed after CPI | Assertion and source |
| --- | --- | --- | --- | --- | --- | --- |
| [instruction, phase] | [ID, interface, version] | [signer/writable flags] | [source of authority] | [approved schema or none] | [names and refresh sites] | [observed change, fee bounds, residual before close, lines] |

## Anchor Implementation or Security Diff

[Insert scoped Rust implementation or the smallest proposed diff after the account matrix.]

| Finding ID and severity | Source path and lines | Affected account or CPI | Broken invariant and impact | Minimal fix and verification |
| --- | --- | --- | --- | --- |
| [ID and severity] | [relative path:Lx–Ly and revision] | [matrix or dependency row] | [property and material effect] | [remediation and defensive assertion] |

## Security Acceptance

- [ ] Signers, runtime owners, discriminators, identities, and stored authorities are bound to the intended roles.
- [ ] Seed encoding and canonical derivation agree across the program, clients, and CPI signers.
- [ ] Initialization is authority-bound, and close, rent refund, and reuse behavior preserve lifecycle invariants.
- [ ] Distinct writable roles reject aliasing, including supplied additional accounts.
- [ ] Each CPI validates the target and minimum role privileges. Unsupported account lists and extensions are rejected.
- [ ] CPI-side changes are reloaded or reborrowed before observed settlement and accounting checks.
- [ ] Budgeted data fits actual allocation, retains rent exemption, and grows only within explicit bounds.
- [ ] Checked arithmetic, conversions, token units, and rounding match the intended business rules.
- [ ] Host and SBF builds, local transaction checks, IDL review, and relevant compute measurements are recorded.
- [ ] Upgrade or rollout preserves intended authority and existing account state.

## Verification and Release

For each settlement branch, pair the valid transaction with its rejection evidence.

| Direction and changed role | Expected and observed program, instruction index and error | Accounts compared after rejection | Valid retry |
| --- | --- | --- | --- |
| [one changed relationship] | [program or earlier runtime failure] | [state, custody, recipient, rent and separate fees] | [net deltas, closure and retained state] |

| Command or check | Toolchain, fixtures, or artifact | Result and evidence |
| --- | --- | --- |
| [exact verification action] | [version, target, and test inputs] | [passed, failed, or unverified] |

- **Open items** — [missing evidence and its release consequence]
- **Disposition** — [Block / Conditional / Pass for reviewed scope, with evidence]
