The Anchor port preserves the escrow’s core settlement rules. The payer authorizes release to the beneficiary, the beneficiary authorizes refund to the payer, and either path pays the full vault balance, including surplus, provided it covers the funded amount. The migration combines creation and funding into one instruction and changes how settlement is observed. (Escrow.sol lines 27–54, escrow.rs lines 11–42, 45–62, 76–110.)

### Account design

- Solidity stores immutable terms and lifecycle state in each contract, which also holds the ERC-20 balance. Anchor stores the payer, beneficiary, mint, vault, amount, escrow ID, and settlement flag in a program-derived account (PDA). Its address derives from a versioned seed, both parties, the mint, and the little-endian ID. A separate SPL token vault PDA derives from the state address, with the state PDA as token authority. The payer funds both accounts at initialization. (Escrow.sol lines 20–39, escrow.rs lines 115–157.)
- Settlement closes the empty vault and returns its lamports to the recorded payer. The retained state PDA prevents reuse of the same payer, beneficiary, mint, and ID tuple. (escrow.rs lines 90–110, 138–147, 172–185.)

### Security controls and migration differences

- Solidity uses `SafeERC20`, `nonReentrant`, caller and state checks, and balance postconditions. Anchor constrains the token program to legacy SPL Token, validates the state and vault PDAs, binds the mint and vault to stored state, checks token authorities, and rejects source or destination aliasing with the vault. Settlement verifies the actor’s signature and the destination’s token authority. Any token account satisfying the recipient and mint checks is eligible. (Escrow.sol lines 4–10, 34–54, escrow.rs lines 45–58, 149–200.)
- Anchor uses `transfer_checked` with the mint’s decimals, reloads affected accounts, and verifies exact vault credit on funding, exact recipient credit on settlement, and an empty vault before closure. The port narrows amounts from `uint256` to `u64` and requires system accounts for the beneficiary at initialization and payer at settlement. Confirm those constraints fit the intended assets and participants. (Escrow.sol lines 20–28, escrow.rs lines 11–32, 76–108, 117–125, 129–137, 169–174.)

### Release evidence

Solidity emits `Funded` and `Settled` with amounts. Anchor retains the funded amount and settlement flag, while the shown code emits no equivalent event and stores neither the settlement direction nor the actual payout. The program ID is explicitly illustrative. The supplied text provides no build, test, or deployment evidence. Release verification should confirm the deployed program identity, both settlement paths, surplus payout, rejection of invalid signers and accounts, vault closure, and prevention of tuple reuse. (Escrow.sol lines 17–18, 40–54, escrow.rs lines 4–5, 33–42, 45–110, 115–125.)
