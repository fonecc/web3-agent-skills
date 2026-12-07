## Account Architecture Matrix

I = `initialize`, S = `settle`, W = writable. Both PDAs derive under the escrow program ID using Anchor’s canonical `bump`. The declared ID is illustrative. Unlisted seeds are absent. [escrow.rs 4–5, 127–201]

| Instruction and account | Type, runtime owner, authority | Seeds, privileges, space, relationships |
|---|---|---|
| I/S escrow | `Account<EscrowState>`, escrow program | `escrow:v1`, payer, beneficiary, mint, little-endian `u64` ID. W. `8 + 4×32 + 2×8 + 1 = 153` bytes. S binds stored mint and vault. |
| I/S vault | `Account<TokenAccount>`, legacy SPL Token, escrow PDA authority | `escrow-vault:v1`, escrow key. W. Legacy token-account layout. Same mint. |
| I payer / S payer | `Signer` / `SystemAccount`. I checks signature only. S requires System ownership. | W. I funds both allocations. S binds stored payer for rent refund. |
| I beneficiary / S actor | `SystemAccount` / `Signer` | Read-only. Beneficiary differs from payer and default key. Actor signs and matches settlement branch. |
| I source / S destination | `Account<TokenAccount>`, legacy SPL Token | W. Legacy token-account layout. Same mint, distinct from vault, authority is payer / selected recipient. |
| I/S mint and token program / I system program | `Account<Mint>` owned by legacy SPL Token, `Program<Token>`, `Program<System>` | Read-only. Legacy mint layout and fixed executable identities. External layouts and rent amounts remain unverified. |

## Behavior and controls

Solidity separates construction from payer-only funding and emits funding and settlement events. Anchor creates and funds atomically, uses `u64` base units instead of `uint256`, and defines no equivalent events. Both authorize payer release and beneficiary refund and pay the full balance, including surplus. Anchor closes the vault to reimburse the payer and retains settled state to prevent tuple reuse. [Escrow.sol 17–54; escrow.rs 11–111]

Legacy SPL Token `TransferChecked` uses writable source and destination, read-only mint, and payer or canonical escrow PDA signature. Close uses writable vault and payer with PDA signature. Reloads and checked deltas enforce exact credit and zero residual before close. Token-2022 is excluded. Extra accounts are neither forwarded nor explicitly rejected. [escrow.rs 13–32, 60–110, 137–200]

**Finding.** Initialization accepts a signer without the System ownership check settlement requires. Apply the same payer ownership constraint at initialization to preserve settlement eligibility. [escrow.rs 130–131, 171–173]

## Release evidence

**Block.** Gates 2–9 have source-level controls. Gate 1 has the payer finding. Gate 10 is unverified. Require pinned dependencies, target cluster and deployment identity, upgrade authority, mint freeze policy, host/SBF builds, stack/compute measurements, IDL/client PDA agreement, and transaction evidence for payout, rejection, rollback, rent refund, and replay prevention.
