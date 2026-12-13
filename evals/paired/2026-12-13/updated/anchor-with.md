## Account Architecture Matrix

| Account | Owner, authority, and lifecycle |
|---|---|
| Escrow `Account<EscrowState>` | Escrow-program-owned, writable in both instructions. Payer funds 153 bytes (`8 + 8 + 4×32 + 8 + 1`). The program derives it from `escrow:v1`, payer, beneficiary, mint, and little-endian `u64` ID. Anchor checks the canonical bump. State survives settlement to prevent reuse of that tuple. `escrow.rs:109–124,138–148,175–185` |
| Vault `Account<TokenAccount>` | Legacy SPL Token-owned and writable, with the escrow PDA as token authority. Payer funds the external token layout at the canonical PDA derived by the escrow program from `escrow-vault:v1` and the escrow key. Settlement binds the stored vault and mint. `escrow.rs:149–157,175–193` |
| Source, destination, mint | Legacy SPL Token types. Source and destination are writable, match the read-only mint, and must differ from the vault. Source authority is the payer. Destination authority is the selected recipient. `escrow.rs:53–58,137,158–165,174,194–200` |
| Principals and programs | Initialization requires a writable payer signer and a distinct, nondefault system-owned beneficiary. Settlement requires the role-bound actor’s signature and the stored payer as writable `SystemAccount` for rent. Typed Token and System program accounts bind program identities. `escrow.rs:45–58,100–108,129–136,165–173,200` |

## Behavior and security controls

Anchor merges deployment-time terms and payer-only funding into atomic initialization. It requires positive `u64` base units, reloads after `TransferChecked`, and records the exact checked vault credit. Release requires the payer and pays the beneficiary. Refund requires the beneficiary and pays the payer. Both pay the full balance, including surplus. `Escrow.sol:20–54`, `escrow.rs:11–41,45–62`

Solidity uses `SafeERC20` and `nonReentrant`. Anchor pins CPIs to legacy SPL Token, uses checked mint decimals, signs payout and close with the validated escrow seeds and canonical bump, reloads both balances, and requires exact receipt and an empty vault before returning vault lamports to the payer and marking settlement. Token-2022 is outside this design. `Escrow.sol:4–10,34–54`, `escrow.rs:2,60–110,165,200`

The EVM events have no Anchor equivalents in the supplied handlers. Indexers need successful transaction status and balance evidence to recover surplus-inclusive payouts. The payer wrapper difference leaves initialization-to-settlement compatibility unverified. Review that path and the accepted mints’ freeze-authority policy. `Escrow.sol:17–18,41,54`, `escrow.rs:11–112,129–137,169–174`

## Release evidence

**Block release pending verification.** The program ID is illustrative. Missing evidence includes the target cluster, deployed identity and upgrade authority, dependency pins, host and SBF builds, stack and compute results, and generated IDL/client PDA agreement. Require local evidence for both settlement directions, role and account rejection, rollback after CPI, exact balances, rent refund, closure, and repeat-init rejection. For a live cutover, reconcile outstanding EVM claims and custody. `escrow.rs:4–5,45–110,127–201`
