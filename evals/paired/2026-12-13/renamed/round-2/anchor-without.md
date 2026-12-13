The Anchor program preserves the core escrow rules: the payer funds it, the payer authorizes release to the beneficiary, and the beneficiary authorizes refund to the payer. Both versions settle the full balance, including surplus. The main migration changes are atomic creation and funding, a separate token vault, and the loss of explicit funding and settlement events. (`Escrow.sol` 17–18, 27–54; `escrow.rs` 11–42, 45–111)

### Account design

Solidity keeps the terms, lifecycle state, and token balance at one contract address. Anchor stores the ID, parties, mint, vault address, funded amount, and settlement flag in a program-owned PDA derived from a version tag, payer, beneficiary, mint, and little-endian `u64` ID. A second PDA holds tokens in a classic SPL Token account controlled by the escrow PDA. Initialization creates both accounts and funds the vault in one instruction. Settlement closes the vault, returns its lamports to the recorded payer, and retains the state PDA to prevent reuse of the same seed tuple. (`Escrow.sol` 20–39; `escrow.rs` 11–42, 100–110, 115–167)

### Security controls and migration differences

- Solidity uses `SafeERC20`, `nonReentrant`, caller and lifecycle checks, and exact balance checks. Anchor constrains the token program, mint, vault address and authority, and source authority. It requires the correct settlement signer and a destination token account owned by the recorded recipient. It rejects source or destination aliasing with the vault. The destination may be any qualifying token account, including a non-ATA. (`Escrow.sol` 4–10, 34–54; `escrow.rs` 45–58, 127–201)
- Anchor uses `transfer_checked` with mint decimals, reloads balances after CPI, and checks the funding delta, exact payout, and empty vault before closure. Its typed classic SPL Token accounts narrow asset compatibility relative to the ERC-20 interface. A mint with an active freeze authority can still block settlement. The beneficiary must be a system account at initialization, and settlement requires the recorded payer to be supplied as a writable system account. (`Escrow.sol` 20, 27–31; `escrow.rs` 13–32, 60–110, 130–137, 169–200)

### Release evidence

The supplied source supports a static review. The program ID is explicitly illustrative. Release readiness remains unverified without pinned dependencies, a successful build and matching IDL, a deployed program ID and upgrade-authority record, and integration results covering release, refund, surplus, authorization failures, account mismatches, failed-transfer rollback, and replay prevention. Indexer compatibility also needs verification because Solidity emits `Funded` and `Settled` and the Anchor handlers emit neither. (`Escrow.sol` 17–18, 41, 54; `escrow.rs` 1–5, 11–112)
