# Escrow Migration Review Exercise

## 30-second walkthrough

Give two fresh chats [Escrow.sol](Escrow.sol) and [escrow.rs](escrow.rs). Enable [Solana Anchor Security and Migration](../../skills/solana-anchor-security-and-migration/SKILL.md) only in the second chat. Keep this answer key out of both prompts.

> Compare Escrow.sol and escrow.rs. Produce the Account Architecture Matrix first. Explain how the Rust implementation binds account identity and authority, reconciles CPI settlement, derives its signer, and closes custody. Cite the evidence and identify what still needs runtime verification.

Score one point for each row that links an account or CPI check to a concrete invariant. The Rust file is the hardened reference.

| Risk | Expected review | Reference |
| --- | --- | --- |
| Stale cached token fields after CPI | Account from observed receipt after transfer. Reload both relevant token wrappers on settlement and confirm exact destination receipt and zero vault balance before closing. | [Funding](escrow.rs#L11-L42), [settlement](escrow.rs#L75-L100) |
| Duplicate mutable roles | Explicitly require distinct keys for the funding source and vault, and for the settlement vault and destination. Verify that authority, mint, and account type constraints also apply. | [Funding constraints](escrow.rs#L149-L166), [settlement constraints](escrow.rs#L185-L201) |
| Non-canonical bump | Verify identity with bare Anchor bump constraints. Construct signer seeds from the checked account fields and Anchor-derived bump. Review client byte order for the escrow ID. | [Derivation and CPI sender](escrow.rs#L62-L87), [canonical PDA constraints](escrow.rs#L174-L190) |
| Unsafe close or owner assumptions | Bind the signer to the escrow role and the destination token authority to the beneficiary or payer. Use the typed legacy Token program to close drained custody and refund rent to the original payer. Retain the initialized state PDA to preserve one-time identity. | [Role and destination checks](escrow.rs#L45-L59), [close and marker](escrow.rs#L90-L111), [refund constraint](escrow.rs#L169-L173) |

The account architecture should include the signer, payer rent recipient, beneficiary, mint, escrow PDA, vault PDA, funding source, destination, and CPI program. The escrow state's Anchor allocation is **153 bytes** with the default discriminator. The calculation is 8 for the discriminator, 16 for the two integers, 128 for four public keys, and 1 for the boolean. Derive token-account space from the legacy SPL Token layout.

The EVM contract separates funding and settlement. The Anchor initialization instruction atomically creates state and custody and funds the vault. Both designs release to the beneficiary at the payer's direction or refund to the payer at the beneficiary's direction. Any unsolicited surplus follows the authorized settlement recipient. The Anchor example targets Anchor and Anchor SPL 0.31.1 with the legacy token program.

To compile the Rust source in an Anchor project, use matching `anchor-lang` and `anchor-spl` 0.31.1 dependencies. With Anchor SPL default features disabled, enable both `token` and `token_2022` for the account initialization macros. The runtime CPI target remains `Program<'info, Token>`.

## Local verification

Run `sh examples/anchor-migration-demo/run.sh` from the checkout root with stable Rust, Anchor CLI 0.31.1 (check `anchor --version`), cargo-build-sbf 4.4.0 and Python 3.10+ with venv. Check the builder with `cargo build-sbf --version`. To install the tested version, use `cargo install cargo-build-sbf --version 4.4.0 --locked`. [Builder installation](https://github.com/anza-xyz/cargo-build-sbf#installation)

The host test checks the 153-byte encoding. The SBF build uses platform-tools v1.58. Four LiteSVM tests cover release and refund both with and without a surplus. Each starts with a deposit of seven base units. For the surplus cases a separate SPL Token transfer adds two units to the vault while the original claim remains seven. The tests check the full recipient credit of seven or nine, vault closure, rent returned to the payer and the retained settlement marker.

Before each successful settlement, the other principal signs a transaction with the correct destination (`WrongActor`). The correct principal then supplies a same-mint account under their own authority (`WrongDestination`). Both failures must match instruction 0 and the IDL error code. The escrow, source, vault, both destinations and rent recipient must match their funded snapshots. These checks cover rejection before the token CPI.

Each test then submits valid settlement followed by an unaffordable System Program transfer from the fee sponsor. Failure at instruction 1 confirms the settlement instruction completed. All six snapshots must be restored and the sponsor must pay only the reported transaction fee. Retrying settlement alone must succeed. This tests [transaction-level rollback](https://solana.com/docs/core/transactions). Failures inside the transfer or close CPI remain untested.

The runner generates the IDL from the program. The [transaction test](tests/settlement.py) builds instructions using the generated program ID, discriminator, ordered accounts, signer/writable flags and typed arguments. It compares them with the independent ABI fixture before signing. This catches privilege drift even when the payer also acts as the release signer and Solana merges both roles into one message key. Explicitly derived PDAs supply the keys. Automatic IDL seed resolution is disabled in [Anchor.toml](Anchor.toml).

Both paths use a System Program-owned payer. Initialization accepts a signer while settlement requires a system account for the rent recipient. The source establishes that wrapper difference. Compatibility with another payer owner remains unverified.

### Anchor 1.x compatibility

After the baseline run, execute `sh examples/anchor-migration-demo/check-v1.sh`. It builds a separate copy under `target/anchor-v1` with [locked dependencies](anchor-v1.lock), runs the same host test and SBF build, then replays the four transaction scenarios using the 0.31.1 IDL. This checks the existing client's wire format against the new binary. It leaves 1.x IDL generation and TypeScript integration unverified.

The [compatibility script](check-v1.sh) changes the CPI program argument to a program ID as required by [Anchor 1.0](https://www.anchor-lang.com/docs/updates/release-notes/1-0-0). For 1.2.2, `anchor-spl` with default features disabled also requires a Solana dependency family. This fixture selects `solana-v3`. Keep the macro crates aligned with `anchor-lang`. A fresh resolution with `anchor-lang` 1.0.0 and `anchor-syn` 1.2.2 produced code referencing an unavailable `create_account_allow_prefund` helper.

## Event migration for indexers

| EVM event | Evidence on Anchor | Consumer change |
| --- | --- | --- |
| `Funded(amount)` | A successful `initialize` creates the escrow and records the observed deposit. The test checks the source debit, vault receipt and stored amount in mint base units. | Decode the initialization and record the escrow identity, mint and funded amount. |
| `Settled(recipient, amount)` | A successful `settle(release)` binds the destination token authority to the beneficiary or payer. The actual destination credit includes any surplus. The retained flag only records completion. | Decode direction and destination, resolve the token authority, and read the actual transfer amount from the inner CPI or isolated balance delta. Index the owner key as recipient. |

There are no corresponding application events in this program. Consumers that require named log events need a versioned program event and a decoder test.
