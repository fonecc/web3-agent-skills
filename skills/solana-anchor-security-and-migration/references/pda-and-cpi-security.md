# PDA and CPI Security

Use this reference when an instruction creates, reads, or signs as a PDA, invokes another program, or accepts dynamic account lists or Token-2022 mints.

## Deterministic addressing and seed design

| Component | Rule | Example |
| --- | --- | --- |
| Domain | Stable, purpose-specific prefix with an explicit schema version when needed | `b"position:v1"` |
| Identity | Fixed-width authority public key, mint key, or stable application identifier | `authority.as_ref()`, `mint.as_ref()` |
| Numeric key | Chosen width and documented endianness across Rust and clients | `u64::to_le_bytes()` |
| Variable input | Bound the original input and hash an unambiguous, domain-separated encoding to a fixed-width digest | Hash a length-prefixed record under a role-specific domain |
| Bump | Canonical bump from derivation for the same program ID and ordered seed list | Anchor bare `bump`, or `find_program_address` outside account validation |

Seeds are hashed as byte sequences without a delimiter between seed slices. Fixed-width components or a canonical encoded digest avoid ambiguity between tuples. Review prefix lengths and namespace differences across all account types in the program. Use at most 15 application seeds when reserving one seed slot for the bump. Each seed is at most 32 bytes. Validate user-controlled input before derivation and use a fallible derivation API when the caller depends on handling errors.

### Derivation, origin, and authority

1. Write each logical record's identity and the expected seed tuple before defining the account wrapper.
2. Use the intended program ID to derive the expected address. A `seeds::program` constraint can validate externally derived accounts. Only the program under whose ID the PDA was derived can supply signature privilege for it.
3. Bind data owner and discriminator independently of the derivation. A PDA can serve as a signer authority without holding program data. A token account at an address derived by your program has the token program as its runtime owner.
4. Use a bare `bump` constraint and `ctx.bumps.<account>` where Anchor checks canonical derivation. A cached bump is optional.
5. When using `bump = state.bump` for an existing record, prove authorized canonical initialization and immutability of the cached field. Use canonical derivation when that evidence is absent.
6. Repeat the same program ID, domain, component encoding, and order in Rust, clients, and integration tests. Include the token program where associated token addressing requires it.
7. Treat authority rotation as a design decision. A PDA derived from the current authority changes address when that authority changes. Use a stable record ID in the seeds when the authority must change without relocating the account.
8. Specify whether a closed address can be initialized again. Keep any durable entitlement or global sequence in separate state.

## CPI and validated signer context

Before a CPI, determine the exact executable identity, expected external ABI, account order, and the least required writable and signer privileges. Pin the single program or bind the selected typed interface to reviewed state. Verify how the target program is upgraded and who governs that change when custody depends on its behavior.

Supply one stable slice of seed slices per PDA signer and keep the bump buffer and key bytes alive until the CPI completes.

### Anchor version selection

Resolve `anchor-lang` and `anchor-spl` from the program's Cargo.lock and features. For derive errors inspect the resolved macro crates too. For example, `anchor-syn` 1.2.2 can emit a prefunding helper missing from `anchor-lang` 1.0.0. Check the CLI, generated IDL and client lockfile independently.

| Project | First argument of `CpiContext::new` and `new_with_signer` | Anchor TypeScript client |
| --- | --- | --- |
| [0.31.1](https://docs.rs/anchor-lang/0.31.1/anchor_lang/context/struct.CpiContext.html) and 0.30.1 | Program `AccountInfo`, e.g. `ctx.accounts.token_program.to_account_info()` | `@coral-xyz/anchor` |
| [1.x starting with 1.0.0](https://www.anchor-lang.com/docs/updates/release-notes/1-0-0) | Program ID, e.g. `ctx.accounts.token_program.key()` | `@anchor-lang/core` |
| Other versions or missing pins | Inspect the resolved constructor signature or mark compatibility unverified | Check package imports against the lockfile |

The example below uses the older signature. On 1.0.0 change only the program argument. Keep individual transfer accounts as account infos. Check the target program identity in both versions. For a port, build each pinned target independently and compare the resulting instruction data and accounts before claiming client compatibility.

### Example: authorized legacy-token vault transfer

This example is an administrator-authorized transfer from one configured vault to one configured recipient token account. Its account context permits the legacy token program only while illustrating the compatible `InterfaceAccount` and `TokenInterface` API. The initializer and governance for the configuration must enforce the intended destination and operator policy. Use a separate reviewed flow for Token-2022 extensions.

```rust
use anchor_lang::prelude::*;
use anchor_spl::token_interface::{self, Mint, TokenAccount, TokenInterface, TransferChecked};

#[account]
pub struct VaultConfig {
    pub authority: Pubkey,
    pub mint: Pubkey,
    pub source: Pubkey,
    pub destination: Pubkey,
}

#[derive(Accounts)]
pub struct SettleVault<'info> {
    pub authority: Signer<'info>,
    #[account(address = anchor_spl::token::ID)]
    pub token_program: Interface<'info, TokenInterface>,
    #[account(mint::token_program = token_program)]
    pub mint: InterfaceAccount<'info, Mint>,
    #[account(
        seeds = [b"vault-config:v1", authority.key().as_ref(), mint.key().as_ref()],
        bump,
        has_one = authority,
        has_one = mint
    )]
    pub config: Account<'info, VaultConfig>,
    /// CHECK: The program derives its signer from the checked config and canonical bump.
    /// This account is used only as a token authority and its data is never read.
    #[account(seeds = [b"vault-signer:v1", config.key().as_ref()], bump)]
    pub vault_authority: UncheckedAccount<'info>,
    #[account(
        mut,
        address = config.source,
        token::mint = mint,
        token::authority = vault_authority,
        token::token_program = token_program
    )]
    pub source: InterfaceAccount<'info, TokenAccount>,
    #[account(
        mut,
        address = config.destination,
        token::mint = mint,
        token::token_program = token_program,
        constraint = source.key() != destination.key() @ VaultError::Alias
    )]
    pub destination: InterfaceAccount<'info, TokenAccount>,
}

pub fn settle_vault(ctx: Context<SettleVault>, amount: u64) -> Result<()> {
    require!(ctx.remaining_accounts.is_empty(), VaultError::UnexpectedAccounts);
    require!(amount > 0, VaultError::BadSettlement);
    let config_key = ctx.accounts.config.key();
    let bump = [ctx.bumps.vault_authority];
    let authority_seeds: &[&[u8]] = &[b"vault-signer:v1", config_key.as_ref(), &bump];
    let signers = &[authority_seeds];
    let before = ctx.accounts.destination.amount;

    let accounts = TransferChecked {
        from: ctx.accounts.source.to_account_info(),
        mint: ctx.accounts.mint.to_account_info(),
        to: ctx.accounts.destination.to_account_info(),
        authority: ctx.accounts.vault_authority.to_account_info(),
    };
    token_interface::transfer_checked(
        CpiContext::new_with_signer(
            ctx.accounts.token_program.to_account_info(),
            accounts,
            signers,
        ),
        amount,
        ctx.accounts.mint.decimals,
    )?;

    ctx.accounts.destination.reload()?;
    let received = ctx.accounts.destination.amount
        .checked_sub(before)
        .ok_or(VaultError::BadSettlement)?;
    require_eq!(received, amount, VaultError::BadSettlement);
    Ok(())
}

#[error_code]
pub enum VaultError {
    UnexpectedAccounts,
    Alias,
    BadSettlement,
}
```

### State and callback checks

- Map what the callee can observe through each account and which values your program reads after return.
- Current Solana runtime rules reject indirect program reentry and permit direct self-invocation subject to runtime limits. Review permitted self-CPI and external hook interactions under the real target constraints.
- Stage protocol state so each supported observer sees coherent data. With Anchor deserialized state, a Rust field assignment usually reaches account bytes on exit. Design any pre-CPI visibility requirement explicitly.
- Release borrows before passing accounts into a CPI. Reload affected wrappers or reborrow zero-copy state after return.
- Check exact receipt or a policy-approved minimum, plus any asset or liability invariants the operation changes. Treat a successful return as completion of the callee call and separately prove the needed application outcome.

## Strict validation for `ctx.remaining_accounts`

These entries skip the automatic checks generated for named accounts. Start by rejecting nonempty lists unless the instruction has a supported dynamic account schema.

1. **Count and order.** Bound the list length and validate the expected order and role of each entry before use.
2. **Address.** Derive or look up each key from authenticated state, a verified external program interface, or a trusted derivation. Validate any PDA under its expected program ID.
3. **Owner and type.** Check the runtime owner and parse the expected account type and discriminator. Verify application fields such as mint, authority, config link, or state version.
4. **Signer and writable.** Verify `is_signer` when an actual signer is required and bind that key to its expected authorization role. Check effective writability. If a schema forbids signer or writable privileges, reject that excess. Build CPI metas with the minimal allowed privileges.
5. **Aliases.** Compare keys against named and dynamic account roles. Reject aliases that merge distinct authority, input, output, or state expectations.
6. **Forwarding.** Populate the invoked account list from validated roles in ABI order. Verify the pinned helper actually passes any extra metas and matching account infos. Limit forwarded privileges and verify the CPI result.

The following example validates exactly one program-owned, read-only receipt metadata PDA. It takes the expected vault key from a previously validated parent account. For optional privileges, implement the exact rule for the supported schema and preserve the observed transaction privilege ceiling.

```rust
use anchor_lang::prelude::*;

#[account]
pub struct ReceiptMeta {
    pub vault: Pubkey,
}

pub fn validate_receipt_meta<'info>(
    remaining: &'info [AccountInfo<'info>],
    vault: Pubkey,
    protected_keys: &[Pubkey],
) -> Result<()> {
    let [item] = remaining else {
        return err!(ExtraError::InvalidAccountList);
    };
    let (expected, _) =
        Pubkey::find_program_address(&[b"receipt-meta:v1", vault.as_ref()], &crate::ID);
    require_keys_eq!(*item.key, expected, ExtraError::WrongAccount);
    require!(!protected_keys.contains(item.key), ExtraError::Alias);
    require!(
        !item.is_signer && !item.is_writable && !item.executable,
        ExtraError::InvalidPrivileges
    );

    let meta = Account::<ReceiptMeta>::try_from(item)?;
    require_keys_eq!(meta.vault, vault, ExtraError::WrongAccount);
    Ok(())
}

#[error_code]
pub enum ExtraError {
    InvalidAccountList,
    WrongAccount,
    Alias,
    InvalidPrivileges,
}
```

`Account::try_from` validates owner and account data for this program-defined type. A schema that needs signer privilege should require `item.is_signer` **and** match the configured principal. A schema expecting an executable entry should validate that program's identity and executable status using appropriate checks.

## SPL Token, Token-2022, and `TokenInterface`

| Review area | Requirement |
| --- | --- |
| Program selection | `Interface<TokenInterface>` permits known SPL Token families. Bind the program to the policy for the chosen mint and ensure mint, source, and destination runtime owners match. Use `mint::token_program` and `token::token_program` constraints where appropriate. |
| Authority and recipient | Bind the token authority separately from runtime program ownership, and bind both token accounts to the expected mint. Confirm delegate and close-authority policy where material. |
| ATA derivation | Derive with wallet or PDA owner, mint, and selected token program under the Associated Token Program. Validate that the expected owner, mint, and token program all agree. |
| Transfer fees | Use base units and observed net receipt. Where the pinned interface provides an expected-fee instruction, enforce the approved fee and still check settlement. Consider scheduled fee updates. |
| Transfer hooks | Allow only reviewed hook programs and mint configurations. Resolve the expected validation account and exact additional metas from the hook interface, then validate owner, type, key order, privileges, and aliases before forwarding. |
| Other extensions | Review CPI guard, permanent delegates, memo requirements, frozen state, non-transferability, and other enabled extensions. Reject unreviewed combinations at the applicable mint and token-account boundaries. |
| Account allocation | Calculate required size with the pinned token library for the approved extensions. Use the corresponding token/ATA initialization path and rent budget. |

The common token interface covers shared operations and base state. Extension data requires version-appropriate parsing and policy. For transfer-hook support, inspect the actual CPI wrapper. In Anchor SPL 0.30.1, `token_interface::transfer_checked` uses the Token-2022 implementation that builds and invokes a fixed four-account transfer. A hook-aware integration needs a compatible instruction builder and explicit additional metas and account infos, or a documented policy rejecting hooks.

### Local verification evidence

- Authenticated use agrees with client PDA derivation and configured program identities.
- Rejected transactions preserve application state and custody. Account separately for transaction fees.
- Accepted token configurations settle the exact or minimum net credited amount, and unsupported configurations are rejected.
- Borrow scopes, account reload, rollback, and compute budget are verified on the target build for supported invocation paths.

### Transaction evidence

1. For each branch, start with a funded fixture and the expected signer, mint and destination. Snapshot the application accounts, vault, recipient balances and rent recipient.
2. Change one relationship. Test a valid signature by the wrong role separately from a correct signer with a same-mint destination owned by the wrong recipient. Keep the fee payer independent when measuring rent.
3. Assert the failing instruction index and the expected error from the intended program. Resolve custom errors against its [versioned error definitions](https://www.anchor-lang.com/docs/features/errors). Check invocation logs for ambiguous CPI errors. A client encoding failure, missing signature or stale blockhash cannot validate an on-chain role check.
4. Compare the snapshots after rejection. [Transaction fees can still be charged](https://solana.com/docs/core/transactions). Submit the valid instruction against the same funded state and check settlement and closure. Distinguish rejection before CPI from evidence of rollback after a CPI.
5. Where the amount can exceed the original claim, repeat with a funded surplus in each direction. To verify transaction rollback, append a deterministic failing instruction after successful settlement in a local VM, check the failure index and unchanged snapshots, then retry settlement alone. Separate this result from failures inside the transfer or close CPI.

## Sources

- Local source reviewed. SolanaAnchorTutorial lessons 2, 3, and 21 and the PDA profile, SOL CPI, Token-2022, and escrow examples.
- Addressing and CPI rules. [Solana PDAs](https://solana.com/docs/core/pda) · [Solana CPI](https://solana.com/docs/core/cpi) · [Anchor PDA constraints](https://www.anchor-lang.com/docs/references/account-constraints)
- Integration APIs and extension behavior. [Anchor token transfer](https://www.anchor-lang.com/docs/tokens/basics/transfer-tokens) · [Token-2022 extensions](https://solana.com/docs/tokens/extensions) · [Anchor SPL 0.30.1 implementation](https://github.com/otter-sec/anchor/blob/v0.30.1/spl/src/token_2022.rs)
