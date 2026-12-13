## Account Architecture Matrix

| Instruction | Account | Ownership, authority, and lifecycle |
|---|---|---|
| Both | `escrow: Account<EscrowState>` | Escrow-program-owned, writable, payer-funded, and retained after settlement. Allocation is `8 + 2×8 + 4×32 + 1 = 153` bytes. Seeds are `escrow:v1`, payer, beneficiary, mint, and little-endian `u64` ID. `has_one` binds mint and vault at settlement. (escrow.rs 109–125, 138–148, 175–185) |
| Both | `vault: Account<TokenAccount>` | Legacy SPL Token owns the data under its standard layout. The escrow PDA is token authority. The payer funds creation. Seeds are `escrow-vault:v1` and escrow key. Both PDAs derive under the escrow program ID with canonical bumps. (escrow.rs 4–5, 138–157, 175–193) |
| Initialize | Payer, beneficiary, source | Writable payer signer funds both accounts and controls the writable, same-mint source. The beneficiary is a distinct, nondefault `SystemAccount`. Source and vault must differ. (escrow.rs 129–164) |
| Settle | Actor, payer, destination | Actor signs. The writable refund account is the stored payer as `SystemAccount` and may coincide with the actor. The writable destination must match the mint, belong to the intended recipient, and differ from the vault. (escrow.rs 45–58, 169–199) |
| Both | Mint and programs | Read-only typed legacy `Mint` and `Program<Token>` pin the token family. Initialization also requires `Program<System>`. (escrow.rs 137, 165–166, 174, 200) |

## Behavior and security controls

`initialize` combines construction and payer funding, replacing allowance-based ERC-20 funding with a payer-authorized `TransferChecked`. It reloads the vault and credits the exact checked delta. Amounts remain in base units, with a narrower `u64` range. Solidity’s `Funded` and `Settled` events have no explicit Anchor equivalents. (Escrow.sol 17–23, 27–54; escrow.rs 11–42, 45–112)

The payer signs release to the beneficiary. The beneficiary signs refund to the payer. Both sweep surplus, require full recipient credit and an empty vault, and use the validated state PDA and canonical bump for transfer and close. Closing returns vault lamports to the payer. Retained state prevents reinitialization of the same tuple. The CPI boundary is fixed legacy SPL Token, with no dynamic accounts forwarded. (Escrow.sol 44–54; escrow.rs 45–110, 138–148, 200)

## Release evidence

**Block.** The source shows the controls above. The deployment ID is illustrative. Dependency pins, target cluster and upgrade authority, host/SBF results, stack and compute measurements, and generated IDL/client agreement remain unverified. Require transaction evidence for both directions, surplus, authority and account rejection, rollback, rent return, and reuse prevention. Also resolve the mint freeze-authority policy and verify whether the initialization `Signer` admits payers that cannot satisfy settlement’s `SystemAccount` requirement. Runtime impact of that mismatch remains unverified. (escrow.rs 4–5, 130–137, 169–174)
