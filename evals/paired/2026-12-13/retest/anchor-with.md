## Account Architecture Matrix

| Instruction | Accounts | Ownership, authority, and lifecycle |
|---|---|---|
| `initialize` | Writable payer `Signer`, beneficiary `SystemAccount`, writable source `TokenAccount` | Payer funds both PDAs and authorizes the source debit. Source must match the payer and mint and differ from the vault. Beneficiary must be distinct and nondefault. `escrow.rs:127–166` |
| Both | Writable `Account<EscrowState>` and vault `Account<TokenAccount>` | The escrow program owns state. Legacy SPL Token owns the vault data, and the escrow PDA controls its tokens. State uses 153 bytes (`8 + 2×8 + 4×32 + 1`). The vault uses the legacy token-account layout. Both are initialized once per tuple. Settlement closes the vault and retains state. `escrow.rs:99–110,115–157,175–193` |
| `settle` | Actor `Signer`, writable payer `SystemAccount`, writable destination `TokenAccount` | Actor must match the branch’s stored authority. The stored payer receives vault lamports. Destination must match the mint and recipient’s token authority and differ from the vault. `escrow.rs:45–58,100–108,169–200` |
| Both | Read-only `Mint` and `Program<Token>`, plus `Program<System>` at initialization | Typed accounts bind the legacy SPL Token boundary and the allocation program. `escrow.rs:2,137,165–166,174,200` |

## Behavior and security controls

- `initialize` combines construction and funding, removing the separate `Empty` phase. The escrow seeds are `escrow:v1`, payer, beneficiary, mint, and little-endian `u64` ID. Vault seeds are `escrow-vault:v1` and escrow key. Both derive under the escrow program with bare `bump`. Settlement checks stored mint and vault links and signs with `ctx.bumps.escrow`. `Escrow.sol:20–41`, `escrow.rs:11–41,63–89,138–157,175–193`
- Payer releases to beneficiary. Beneficiary refunds to payer. Both branches pay the entire vault, including surplus, subject to the funded minimum. Anchor uses `u64` base units and checked transfers. Reloads verify exact funding, exact destination credit, and zero residual before closure. The typed legacy CPI boundary excludes Token-2022 hooks. Extra accounts are neither forwarded nor explicitly rejected. Anchor omits the Solidity events, so indexers need successful transaction and balance evidence. `Escrow.sol:17–18,34–54`, `escrow.rs:11–42,45–111`

## Release evidence

**Block.** Source review only. The program ID is illustrative. Require pinned Anchor, Anchor SPL, and Solana versions, target deployment identity and upgrade authority, host and SBF builds, stack and compute measurements, and generated IDL checks for account order, flags, and client PDA derivation. `escrow.rs:4–5,127–201`

Verify both branches with surplus, wrong signer and destination, rollback and valid retry, rent refund, and blocked recreation. Confirm whether a payer accepted as `Signer` at initialization can fail settlement’s `SystemAccount` requirement. Custody impact remains unverified. `escrow.rs:45–61,99–110,130–131,171–173`
