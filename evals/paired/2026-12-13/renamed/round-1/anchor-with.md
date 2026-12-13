## Account Architecture Matrix

| Accounts | Ownership, authority, and lifecycle |
|---|---|
| `escrow` · `Account<EscrowState>` | Program-owned, writable in both instructions. Payer funds `init`. Allocation is `8 + 8 + 4×32 + 8 + 1 = 153` bytes. Settlement retains the record to prevent reuse of the same tuple. `escrow.rs:109–148,175–185` |
| `vault` · `Account<TokenAccount>` | Writable legacy SPL Token account, with `escrow` as token authority. Payer funds creation using the legacy token-account layout. Settlement binds the stored vault and mint, then closes the empty vault to the recorded payer. `escrow.rs:98–108,149–157,182–193` |
| Principals | A writable payer `Signer` initializes. The beneficiary is a distinct, nondefault `SystemAccount`. Settlement requires an `actor` signer and the recorded payer as a writable `SystemAccount` for the rent refund. `escrow.rs:45–58,129–136,169–173` |
| Mint, source, destination, programs | Legacy SPL owns the typed mint and token accounts. The writable source binds payer authority. The writable destination binds recipient authority. Both bind the mint and reject vault aliasing. Typed Token and System programs establish executable identities. `escrow.rs:53–58,137–166,174–200` |

## Behavior and security controls

Both PDAs derive under the declared program ID with canonical `bump` constraints. State seeds are `["escrow:v1", payer, beneficiary, mint, escrow_id.to_le_bytes()]`. Vault seeds are `["escrow-vault:v1", escrow]`. Settlement signs token CPIs with the validated state tuple and `ctx.bumps.escrow`. `escrow.rs:4–5,63–88,100–108,138–155,175–192`

`initialize` combines construction and funding. Payer-authorized `TransferChecked` reloads the vault and verifies exact receipt before recording credit. Release requires the payer and pays the beneficiary. Refund reverses those roles. Both pay the entire vault balance, including surplus, after checking the funded minimum. Settlement reloads both balances, verifies exact credit and zero vault balance, closes the vault, and marks the record settled. The fixed legacy-token CPI path replaces Solidity’s guarded ERC-20 calls. `Escrow.sol:27–54; escrow.rs:11–41,45–110`

## Release evidence

**Block pending verification.** Initialization accepts a payer `Signer`, while settlement requires that payer to be system-owned. Verify reachability and settlement compatibility on the pinned build, then align payer constraints if needed. Approve the mint freeze-authority policy and define checked `uint256`-to-`u64` base-unit conversion, live-claim reconciliation, and indexer handling for the missing `Funded` and `Settled` events. `Escrow.sol:17–23,34–54; escrow.rs:11–42,45–111,130–131,172–173`

The supplied program ID is illustrative. Release evidence is missing for deployment identity and upgrade authority, dependency and toolchain pins, host and SBF builds, stack and compute measurements, and client IDL and PDA agreement. Require transaction evidence for both directions, wrong-role and account rejection, rollback, surplus, rent refund, retained state, and repeat rejection. `escrow.rs:4–5,45–110,169–200`
