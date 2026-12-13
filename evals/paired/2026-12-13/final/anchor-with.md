## Account architecture matrix

S = signer, W = writable, R = read-only. PDAs derive under the escrow program ID using canonical bumps.

| Instruction | Account and type | Owner, authority, and constraints |
|---|---|---|
| Initialize | Payer `Signer` (S/W), beneficiary `SystemAccount` (R) | Payer authorizes funding and funds both allocations. Beneficiary is System-owned, nondefault, and distinct. `escrow.rs:129–155` |
| Both | Escrow `Account<EscrowState>` (W) | Program-owned PDA `[escrow:v1, payer, beneficiary, mint, id as LE u64]`. Payer creates it once. Settlement checks stored mint and vault. Allocation is `8 + 2×8 + 4×32 + 1 = 153` bytes. `escrow.rs:115–148,175–185` |
| Both | Vault `Account<TokenAccount>` (W) | Legacy SPL Token-owned, 165 bytes. PDA `[escrow-vault:v1, escrow]`, with escrow as token authority and the selected mint bound. Settlement closes it and retains state. `escrow.rs:99–110,149–157,186–193` |
| Initialize / settle | Source / destination `Account<TokenAccount>` (W) | Legacy SPL Token-owned, 165 bytes. Same mint, each distinct from vault. Source authority is payer. Destination authority is the branch recipient. `escrow.rs:54–58,158–164,194–199` |
| Settle | Actor `Signer` (S), payer `SystemAccount` (W) | Actor must match the branch role. Stored payer receives vault lamports. `escrow.rs:45–58,100–108,169–173` |
| Both | Mint `Account<Mint>`, token `Program<Token>` (R) | Legacy SPL Token mint and executable. Initialize additionally requires `Program<System>` (R). `escrow.rs:137,165–166,174,200` |

## Behavior and controls

`initialize` combines construction and payer-only funding atomically, checks positive `u64` base units, then reloads the vault and verifies exact credit. Solidity exposes an unfunded state and uses `uint256`. Anchor omits `Funded` and `Settled` events. `Escrow.sol:17–42,54`; `escrow.rs:11–42,45–112`

Release requires payer signature and a beneficiary-authorized destination. Refund reverses those roles. Both sweep surplus. Legacy SPL Token `TransferChecked` uses payer authority for funding and canonical escrow PDA signing for settlement. Settlement reloads both balances, checks exact receipt and an empty vault, then closes custody and records settlement. `Escrow.sol:44–54`; `escrow.rs:13–32,45–110`

## Release evidence

**Block.** Source shows role, alias, CPI target, accounting, and lifecycle checks. The payer wrapper mismatch leaves compatibility unverified. Confirm supported payer types can complete both instructions. Explicitly approve mint freeze authority policy. `escrow.rs:130–137,171–174`

Provide the target cluster, production program ID and upgrade authority, pinned toolchain, host/SBF builds, compute and stack results, and generated IDL checks for seeds, account order, flags, and encoding. Verify both branches, surplus, rent refund, repeat rejection, and rollback after CPI in local transactions. Reconcile existing claims and verify indexer handling of successful transactions. The supplied ID is illustrative. `escrow.rs:4–5,45–110`
