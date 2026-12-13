## Account Architecture Matrix

`S` means signer and `W` means writable. Both PDAs derive under the escrow program ID using canonical bumps.

| Account | Owner, authority, and privileges | Address, allocation, and constraints |
|---|---|---|
| Escrow `Account<EscrowState>` | Escrow program owns state. W on initialize and settle. | `escrow:v1`, payer, beneficiary, mint, LE `u64` ID. Payer funds `8 + 8 + 4×32 + 8 + 1 = 153` bytes. Settlement binds mint and vault. `escrow.rs:115–148,175–185` |
| Vault `Account<TokenAccount>` | Legacy SPL Token owns data. Escrow PDA is token authority. W on both instructions. | Payer funds legacy token-account layout. Seeds are `escrow-vault:v1`, escrow key. Both instructions bind mint and authority. `escrow.rs:149–157,186–193` |
| Principals | Initial payer `Signer` S/W, beneficiary `SystemAccount` read-only, settlement actor `Signer` S, refund payer `SystemAccount` W. | No PDA constraint or program allocation. Beneficiary differs from payer and default key. Actor matches branch role. Refund payer matches stored payer. `escrow.rs:48–58,129–136,169–173` |
| Mint, source, destination, programs | Legacy SPL Token owns typed mint and token accounts. Mint is read-only. Source and destination are W. Typed Token and System programs are read-only. | External layouts. Source authority is payer. Destination authority is branch recipient. Both match mint and must differ from vault. ATA derivation is optional. `escrow.rs:54–58,137,158–166,174,194–200` |

## Behavior and controls

- **Funding.** Anchor combines constructor and payer-only funding into atomic `initialize`, with no persistent empty state. It uses payer-authorized `TransferChecked` at mint decimals, reloads the vault, and credits the exact checked delta in `u64` base units versus Solidity’s `uint256`. `Escrow.sol:20–42` · `escrow.rs:11–42`
- **Settlement.** Payer signs release to beneficiary. Beneficiary signs return to payer. Both pay the full vault balance, including surplus. Solidity uses `SafeERC20`, `nonReentrant`, and balance checks. Anchor pins legacy SPL Token, uses the canonical escrow PDA signer for transfer and close, reloads both balances, requires exact receipt and an empty vault, refunds vault lamports to payer, and retains settled state to prevent tuple reuse. Solidity emits events. Anchor clients need successful transaction and balance evidence for equivalent indexing. `Escrow.sol:17–18,44–54` · `escrow.rs:45–111,200`

## Release evidence

**Block release.** The controls above are source observations. The program ID is illustrative. Verify cluster, deployed identity, upgrade authority, pinned Anchor/Anchor SPL/Solana versions, host and SBF builds, stack and compute limits, and generated IDL/account metas against client derivation. `escrow.rs:4–5,63–89,127–201`

Verify both settlement branches, wrong-signer and wrong-destination rejection, post-CPI rollback, rent refund, and reuse prevention. Initialization uses `Signer` while settlement requires a system-owned payer. Verify reachability under pinned initialization rules before treating that mismatch as a lockup finding. `escrow.rs:90–110,129–153,169–173`
