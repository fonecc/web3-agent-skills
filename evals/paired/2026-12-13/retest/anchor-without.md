The Anchor port preserves the core escrow behavior. The payer funds a fixed amount, the payer can release the escrow to the beneficiary, and the beneficiary can return it to the payer. Either settlement pays the full vault token balance, including surplus. Release readiness remains unverified from the supplied source. (Escrow.sol lines 34–54, escrow.rs lines 11–41, 45–61, 76–110)

### Account design

- Solidity keeps immutable terms and lifecycle state in one contract per escrow. Anchor combines creation and funding in `initialize` and stores the terms in a program-owned state PDA derived from the payer, beneficiary, mint, and little-endian `u64` escrow ID. The state records the vault, funded amount, and settlement flag. Amounts also narrow from `uint256` to `u64`. (Escrow.sol lines 20–41, escrow.rs lines 11–41, 115–148)
- A separate PDA holds the tokens, with the state PDA as its token authority. Settlement closes the vault, returns its lamports to the recorded payer, and retains the settled state PDA to prevent reuse of the same seed tuple. (escrow.rs lines 63–85, 100–110, 149–157, 172–173)

### Security controls and migration differences

- Initialization requires a payer signature and a same-mint source owned by that payer. Settlement requires the expected actor’s signature and a same-mint destination whose token authority is the intended recipient. PDA derivation, `has_one` checks, vault authority checks, and explicit source/destination alias checks bind the accounts. The typed token program pins the CPI to legacy SPL Token. (escrow.rs lines 45–58, 127–200)
- Solidity uses `SafeERC20`, `nonReentrant`, and a terminal state written before payout. Anchor uses checked token CPIs, PDA signing, and reloaded balances to verify exact vault credit on funding, exact recipient credit on settlement, and an empty vault before closure. (Escrow.sol lines 4–10, 34–54, escrow.rs lines 13–32, 60–110)
- Initialization accepts the payer as a `Signer`, while settlement requires the recorded payer to be a `SystemAccount`. A payer accepted during initialization may therefore fail settlement account validation. The beneficiary is also restricted to a `SystemAccount` at initialization. The Solidity `Funded` and `Settled` events have no counterpart in the supplied Rust handlers. (Escrow.sol lines 17–18, 41, 54, escrow.rs lines 11–42, 45–111, 129–136, 169–174)

### Release evidence

The declared program ID is explicitly illustrative. The supplied material includes no build or test results, dependency lockfile, IDL, or deployed program identity. Release evidence should include a reproducible build tied to the deployment ID and integration results covering both settlement paths, surplus payout, authorization and account validation, failure atomicity, vault closure, and replay prevention. (escrow.rs lines 1–5, 11–110, 127–200)
