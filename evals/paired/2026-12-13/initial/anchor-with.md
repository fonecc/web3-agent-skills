## Account architecture matrix

Both PDAs derive under the declared escrow program ID and use Anchor’s canonical bump. The payer funds both allocations during `initialize`. (`escrow.rs` 4–5, 127–167, 175–193)

| Account | Ownership, privileges, and lifecycle |
|---|---|
| Escrow | Program-owned writable `Account<EscrowState>`. Seeds are `escrow:v1`, payer, beneficiary, mint, and little-endian `u64` ID. Allocation is `8 + 2×8 + 4×32 + 1 = 153` bytes. Retained after settlement to prevent reuse of the same tuple. (`escrow.rs` 109–125, 138–148, 175–185) |
| Vault | Writable legacy SPL Token account at `["escrow-vault:v1", escrow key]`. The escrow PDA is its token authority. Settlement checks the stored vault address and mint, then closes the vault to the recorded payer. (`escrow.rs` 99–108, 149–157, 172–193) |
| Principals and token accounts | Initialization requires a writable payer signer, a distinct nonzero system-owned beneficiary, and a writable payer-authorized source. Settlement requires the designated actor’s signature, a writable system-owned payer, and a writable destination whose token authority matches the recipient. Both flows bind the token accounts to the supplied mint and explicitly reject vault aliasing. (`escrow.rs` 45–58, 129–166, 169–200) |

## Behavior and security

- `initialize` combines construction and funding. It accepts positive `u64` base units instead of `uint256`, invokes `TransferChecked` with the payer signer, reloads the vault, and records the exact credited amount. Release remains payer-authorized and refund beneficiary-authorized. Both sweep the entire vault balance, including surplus, after checking it covers principal. Settlement signs with the validated escrow seeds and canonical bump, reloads both token accounts, checks exact receipt and an empty vault, then closes and marks settled. (`Escrow.sol` 20–54, `escrow.rs` 11–41, 45–111)
- Typed CPI accounts pin legacy SPL Token and exclude Token-2022. The fixed token calls forward no additional accounts. The Anchor code emits no equivalents for `Funded` or `Settled`, so indexers need a verified successful-transaction decoding path. (`Escrow.sol` 17–18, 41–54, `escrow.rs` 1–2, 13–42, 74–111, 165–166, 200)
- **Finding — payer eligibility.** Initialization checks a `Signer`, while settlement additionally requires that recorded key to be system-owned. Align the initialization constraint with settlement to prevent admitting a payer that cannot receive vault closure proceeds. (`escrow.rs` 130–131, 172–173)

## Release disposition

**Block.** The program ID is illustrative. Target cluster, deployment and upgrade authority, pinned dependencies, host/SBF builds, stack and compute measurements, and generated IDL/client agreement are unverified. Require transaction evidence for both settlement directions, exact surplus payout, rent refund, replay rejection, account constraint rejection, and rollback after CPI failure. Confirm the admitted mint and freeze-authority policy before deployment. (`escrow.rs` 4–5, 45–111, 127–200)
