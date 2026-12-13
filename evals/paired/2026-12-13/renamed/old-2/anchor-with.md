## Account architecture matrix

`S` = signer, `W` = writable. Both PDAs derive under the illustrative program ID using canonical Anchor bumps. (`escrow.rs:4–5,138–156,175–192`)

| Account | Type, ownership, and authority | Identity, privileges, and lifecycle |
|---|---|---|
| Escrow | Program-owned `Account<EscrowState>` | `["escrow:v1", payer, beneficiary, mint, id_u64_le]`; W in both instructions. Payer funds 153 bytes (`8 + 8 + 4×32 + 8 + 1`). Written at funding and settlement, then retained to prevent tuple reuse. (`escrow.rs:109–110,115–148,175–185`) |
| Vault | Legacy SPL `Account<TokenAccount>`; escrow PDA is token authority | `["escrow-vault:v1", escrow]`; W in both instructions. Payer funds legacy token layout. Bound to mint and stored vault key; closed to payer. (`escrow.rs:100–108,149–157,182–193`) |
| Principals | Initialize payer `Signer` (S/W), beneficiary `SystemAccount`; settle actor `Signer` (S), stored payer `SystemAccount` (W) | Beneficiary must be distinct and nondefault. Actor matches the selected role and may equal the refund payer. (`escrow.rs:45–58,129–136,170–173`) |
| Mint, source, destination, programs | Legacy SPL `Account<Mint/TokenAccount>`; typed Token and System programs | Mint and programs read-only. Source and destination W, mint-bound and distinct from vault. Token authorities are payer and selected recipient, respectively. (`escrow.rs:53–58,137–166,174–200`) |

## Behavior and controls

`initialize` combines constructor and payer-only funding, credits the exact observed deposit, and uses `u64` base units versus `uint256`. Release requires payer signature and pays the beneficiary’s token account. Refund requires beneficiary signature and pays the payer’s token account. Both sweep surplus. Clients must supply explicit accounts and reconstruct event-equivalent data from successful transactions because Anchor emits no matching events. (`Escrow.sol:17–25,27–54`; `escrow.rs:11–61,76–111`)

Legacy SPL `TransferChecked` uses mint decimals and the payer signature or canonical escrow PDA signature. Reloads enforce exact credit and zero remaining custody before PDA-authorized close. Extra accounts are neither forwarded nor explicitly rejected. Token-2022 is excluded by typed wrappers. (`escrow.rs:1–2,13–32,60–110,137–200`)

## Release evidence

**Block release.** Source establishes the controls above. Deployment identity, cluster, loader and upgrade authority, dependency pins, host/SBF builds, stack and compute measurements, and generated IDL/client account metadata remain unverified. Verify the EVM-to-SPL mint mapping and freeze authority policy.

The initializer’s payer wrapper is broader than settlement’s. Verify supported payer types across funding and both settlement branches before classifying any custody impact. Record transaction evidence for authorization and account rejection, rollback after CPI, exact surplus payout, rent recovery, and reuse rejection. Reconcile existing EVM claims and balances if this is a live cutover. (`escrow.rs:4–5,11–42,45–110,129–166,170–200`)
