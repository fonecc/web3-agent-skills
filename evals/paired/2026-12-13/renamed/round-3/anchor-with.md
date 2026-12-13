## Account Architecture Matrix

| Instruction | Account and owner | Authority, privileges, and allocation |
|---|---|---|
| Both | `escrow`, program-owned `Account<EscrowState>` | Writable. PDA under the declared program ID, seeded by `escrow:v1`, payer, beneficiary, mint, and little-endian `u64` ID. Bare `bump` checks canonical derivation. Payer funds `8 + 2×8 + 4×32 + 1 = 153` bytes. State binds mint and vault and persists after settlement. `escrow.rs:4–5,109–110,115–148,175–185` |
| Both | `vault`, legacy SPL `Account<TokenAccount>` | Writable, payer-funded standard token layout. PDA under the escrow program, seeded by `escrow-vault:v1` and escrow key with canonical bump. Its token authority is the escrow PDA. `escrow.rs:149–157,186–193` |
| Both | Legacy SPL mint and token accounts | Read-only typed mint. Writable source belongs to the payer, writable destination belongs to the selected recipient. Each matches the mint and must differ from the vault. Standard SPL layouts. `escrow.rs:54–58,137,158–165,174,194–200` |
| Initialize / settle | Principals and programs | Initialize uses a writable payer `Signer` and a distinct, nondefault beneficiary `SystemAccount`. Settle uses an actor `Signer` and a writable, address-bound payer `SystemAccount` for rent. These roles have no PDA seeds or program allocation. Typed legacy Token and initialization System programs pin executable identities. `escrow.rs:129–174,200` |

### Migration and controls

Solidity separates construction and payer-only allowance funding. Anchor combines creation and exact funding in one instruction using payer signature and source authority. Amounts narrow from `uint256` to `u64` base units. In both versions, the payer releases to the beneficiary or the beneficiary refunds the payer, including all surplus. Anchor closes the emptied vault to the payer and retains the settled record to prevent reuse of the same tuple. Solidity’s `Funded` and `Settled` events require replacement indexing from successful Anchor transactions and balance changes. `Escrow.sol:17–55`, `escrow.rs:11–111`

Checked CPIs use legacy SPL Token, excluding Token-2022. Settlement signs with the validated escrow tuple and canonical bump. Reloads and checked deltas verify exact credit and zero residual before closure. Confirm the accepted mint freeze policy. The payer’s wrapper changes between instructions, so payer compatibility remains unverified. `escrow.rs:2,19–32,60–110,130–131,171–173`

### Release disposition — Block

The program ID is illustrative. Supply target identity and upgrade authority, dependency/toolchain pins, host and SBF builds, stack/compute results, and IDL/account-meta parity. Require transaction evidence for both branches, including surplus, rent, replay, wrong signer and destination independently, payer compatibility, and rollback after CPI. Before migrating live escrows, reconcile claims, balances, and identities. `escrow.rs:4–5,45–111,127–201`
