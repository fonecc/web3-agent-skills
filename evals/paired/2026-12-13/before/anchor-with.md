## Account Architecture Matrix

I = `initialize`, S = `settle`, W = writable, sig = required signer. Unmarked roles require neither flag. Both PDAs use the escrow program ID and Anchor’s canonical `bump`. The declared ID is illustrative. (`escrow.rs:4–5,127–201`)

| Scope / account | Wrapper, runtime owner, authority | Seeds, flags, allocation and bindings |
|---|---|---|
| I/S escrow | `Account<EscrowState>`, escrow program | `escrow:v1`, payer, beneficiary, mint, `u64` ID little-endian. W. 153 bytes = 8 discriminator + 4×32 + 2×8 + 1. Payer funds creation. S binds stored mint and vault and retains state. |
| I/S vault | `Account<TokenAccount>`, legacy SPL Token, escrow PDA authority | `escrow-vault:v1`, escrow key. W. Legacy token-account layout. Payer funds creation. Same mint, closed at settlement. |
| I/S source / destination | `Account<TokenAccount>`, legacy SPL Token | W, legacy layout, no PDA constraint. Both match mint and differ from vault. Source authority is payer. Destination authority is the selected recipient. |
| I/S mint | `Account<Mint>`, legacy SPL Token | External mint layout, no seeds. I supplies it. S binds it to state. |
| I payer / beneficiary | `Signer` / `SystemAccount` | Payer sig/W, owner unconstrained. Beneficiary System-owned, distinct and nondefault. No program allocation. |
| S actor / payer | `Signer` / `SystemAccount` | Actor sig, owner unconstrained. Payer W, System-owned, bound to stored key. Roles coincide on release. |
| I/S programs | `Program<Token>` and I-only `Program<System>` | Typed executable identities, external accounts. |

## Behavior and controls

`initialize` combines construction and funding into one transaction. Amounts narrow from `uint256` to `u64` base units. Payer releases to beneficiary, beneficiary refunds to payer, and either path pays the recorded vault balance including surplus. Rust provides no equivalent escrow events. (`Escrow.sol:17–54`, `escrow.rs:11–112`)

Legacy SPL Token `TransferChecked` takes source, mint, destination and authority. Balance accounts are writable, with payer signing funding and the canonical escrow PDA signing payout and close. Reloads verify exact credit and an empty vault before close returns lamports to payer. Retained state prevents reuse of the full seed tuple. Extra accounts are ignored and never forwarded. (`escrow.rs:13–41,45–110`)

**Finding.** Initialization accepts a payer signer of any runtime owner, while settlement requires that key to be System-owned. An admitted payer can therefore make both settlement directions unavailable. Apply the same ownership constraint at initialization. (`escrow.rs:130–131,171–173`)

**Release decision — Block.** Missing evidence includes deployment identity and upgrade authority, mint policy including freeze authority, pinned host/SBF builds and compute measurements, IDL/PDA agreement, and transaction tests for both directions, rejection, rollback, rent refund and ID reuse.
