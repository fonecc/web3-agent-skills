## Account architecture matrix

`S` = signer, `W` = writable. Both PDAs derive under the escrow program ID using Anchor’s canonical `bump`. The declared ID is illustrative. (escrow.rs:4–5, 138–156, 175–192)

| Account | Runtime owner and authority | Address, privileges, and allocation |
|---|---|---|
| `escrow: Account<EscrowState>` | Escrow program | `escrow:v1`, payer, beneficiary, mint, ID as LE `u64`. W in both instructions. 153 bytes = 8 discriminator + 4×32 + 2×8 + 1. Payer funds creation. State persists after settlement. (escrow.rs:109–148, 175–185) |
| `vault: Account<TokenAccount>` | Legacy SPL Token. Escrow PDA is token authority. | `escrow-vault:v1`, escrow key. W in both. Payer funds the legacy token-account layout. Settlement binds the stored vault and mint. (escrow.rs:149–157, 175–193) |
| Principals | Initialize uses payer `Signer` and distinct, nondefault beneficiary `SystemAccount`. Settle uses actor `Signer` and stored payer `SystemAccount`. | Initialize payer S/W, beneficiary read-only. Settle actor S, payer W for rent refund. (escrow.rs:129–136, 170–173) |
| `mint`, `source`, `destination`, programs | Typed legacy SPL mint and token accounts. Typed Token and System programs. | Mint/programs read-only. Source W, payer-authorized. Destination W, recipient-authorized. Both match mint and exclude vault aliases. (escrow.rs:53–58, 137–166, 194–200) |

## Migration and controls

`initialize` combines constructor and funding. The payer authorizes `TransferChecked`, and a reloaded, checked vault delta establishes exact credit. `settle` requires the payer’s signature for release to the beneficiary or the beneficiary’s signature for refund to the payer. The escrow PDA signs the legacy SPL transfer of the full vault balance, including surplus. Reloaded balances must show exact recipient credit and an empty vault before it closes to the payer. Retained state prevents reuse of the same seed tuple. (Escrow.sol:27–54, escrow.rs:11–41, 45–110)

Solidity uses `nonReentrant`. Anchor’s custody calls target typed legacy SPL Token, with no Token-2022 hooks or forwarded extra accounts. Base-unit amounts narrow from `uint256` to `u64`. Anchor omits the Solidity events, so indexers need successful transaction data and balance changes. (Escrow.sol:17–23, 34–54, escrow.rs:2, 11–42, 45–111, 165, 200)

## Release evidence

**Block.** Source review only. Initialization accepts payer `Signer`, while settlement requires payer `SystemAccount`. Reachable impact is unverified. Verify payer ownership compatibility, mint freeze policy, target cluster/program ID and upgrade authority, pinned Anchor/Solana versions, host/SBF builds, stack and compute, and IDL/client derivation and account metas. Require local evidence for both settlement branches, surplus, role and account rejection, post-CPI rollback, rent refund, and replay prevention. (escrow.rs:4–5, 90–110, 129–200)
