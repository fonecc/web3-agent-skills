# Escrow Migration Review Exercise

## 30-second walkthrough

Give two fresh chats [Escrow.sol](Escrow.sol) and [escrow.rs](escrow.rs). Enable [EVM to Anchor Migrator](../../skills/evm-to-anchor-migrator/SKILL.md) only in the second chat. Keep this answer key out of both prompts.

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
