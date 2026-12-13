The Anchor port preserves the EVM escrow’s release and refund rules, exact-transfer checks, and surplus payout. It changes the lifecycle by funding during initialization and closing the token vault at settlement while retaining the escrow record. I would hold release until the payer account constraint is resolved and the deployment and test evidence is available. (Escrow.sol 27–54; escrow.rs 11–42, 45–110)

### Account design

- Solidity stores immutable terms and an `Empty → Funded → Settled` state in each contract instance. Anchor stores the parties, mint, vault, funded amount, ID, and settlement flag in a state PDA derived from the payer, beneficiary, mint, and ID. A separate PDA holds the tokens under the state PDA’s authority. Retaining the state prevents reuse of the same seed tuple. Closing the vault returns its lamports to the recorded payer. (Escrow.sol 20–41, 47–54; escrow.rs 100–110, 115–157, 170–193)
- Anchor combines creation and funding in one instruction and accepts any same-mint destination token account owned by the entitled recipient. Solidity exposes a separate `fund` call and emits `Funded` and `Settled` events. The Anchor handlers have no corresponding explicit events. (Escrow.sol 17–18, 34–54; escrow.rs 11–58, 90–112, 194–200)

### Security controls and finding

- Solidity uses caller and state checks, `SafeERC20`, `nonReentrant`, and balance postconditions. Anchor checks the actor’s signature and identity, binds the state to the mint and vault, validates token authorities, and rejects vault aliasing. It uses checked transfers through the legacy SPL Token program and signs settlement CPIs with the state PDA. Both implementations pay the full vault balance, enforce the funded minimum, and verify exact recipient credit and an empty vault. (Escrow.sol 4–10, 34–54; escrow.rs 13–32, 45–108, 149–165, 170–200)
- **Potentially stranded funds.** Initialization accepts a payer as `Signer` without requiring System Program ownership. Settlement requires that same key to be a `SystemAccount`, even on release. A payer that can fund and initialize but fails that ownership check would block both settlement paths. Align the payer requirements and verify rejection before funding for unsupported payer accounts. (escrow.rs 11–41, 129–148, 170–173)

### Release evidence

The supplied source labels the program ID illustrative. Build and deployment verification remain open, including pinned dependencies, a repeatable build, the deployed program ID and upgrade authority, and integration results. Release tests should exercise both settlement paths, unauthorized signers, invalid account bindings, surplus payout, failed-transfer rollback, vault closure and rent return, and attempted reuse of the retained state PDA. (escrow.rs 1–5, 11–110, 127–200)
