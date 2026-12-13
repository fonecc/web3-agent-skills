The Anchor version preserves the settlement roles and full-balance payout. It combines escrow creation and funding into one instruction, so a successfully initialized escrow is already funded. The Solidity contract instead has a separate `Empty` state and payer-only `fund()` call. (`Escrow.sol` 24–41, 44–54; `escrow.rs` 11–42, 45–61)

### Account design

- A program-derived address (PDA) stores the escrow ID, payer, beneficiary, mint, vault, funded amount, and settlement flag. Its seeds scope the ID to the payer, beneficiary, and mint. A separate vault PDA is an SPL token account for that mint, with the escrow PDA as its token authority. Settlement closes the vault, returns its lamports to the payer, and retains the state PDA to prevent reuse of the same seed tuple. (`escrow.rs` 100–125, 127–157)
- Settlement accepts any same-mint token account whose token authority is the authorized recipient. The typed token program targets classic SPL Token, so asset compatibility needs to be checked when mapping the configured ERC-20 to a Solana mint. (`Escrow.sol` 20–31; `escrow.rs` 2, 53–58, 158–166, 186–200)

### Security controls and migration gaps

- Solidity uses `SafeERC20`, `nonReentrant`, caller and state checks, and balance assertions. Anchor uses signer checks, PDA seeds, `has_one` bindings, mint and token-authority constraints, and explicit source/vault and destination/vault alias checks. Both require exact funding and exact receipt of the full settlement balance, including surplus. Anchor reloads the token accounts after CPI to verify the resulting balances. (`Escrow.sol` 34–54; `escrow.rs` 11–32, 45–110, 158–200)
- Initialization accepts the payer as a `Signer`, while settlement requires that same address to be a `SystemAccount`. A payer that can fund initialization but fails the settlement account constraint could leave funds locked. Enforce the same payer requirement at initialization or revise the settlement constraint. The beneficiary is also restricted to a system-owned account, and amounts narrow from `uint256` to `u64`. (`Escrow.sol` 20–31; `escrow.rs` 11, 117–137, 169–174)

### Release evidence

The program ID is illustrative. The supplied source provides no build, test, or deployment evidence. Release verification should cover the deployed program ID and upgrade authority, payer account compatibility, both settlement paths, rejection of invalid accounts and signers, surplus payout, vault closure, and ID reuse prevention. Solidity emits `Funded` and `Settled` events. The Anchor handlers contain no corresponding event emissions, so verify how existing indexers will track those transitions. (`Escrow.sol` 17–18, 41, 54; `escrow.rs` 4–5, 11–112)
