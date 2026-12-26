# Anchor Top 10 Pitfalls

The original SolanaAnchorTutorial lessons distinguish explicit accounts, authorization, storage allocation, and CPI from their Solidity analogues. Apply these checklists to the resolved Anchor and runtime versions.

Each secure example is an independent program module for Anchor 0.30.1 or a compatible later release, with the enclosing program's `declare_id!` at crate root. Handler helpers assume the named `Accounts` context has been validated. In section 2, [Anchor 1.0](https://www.anchor-lang.com/docs/updates/release-notes/1-0-0) takes `ctx.accounts.token_program.key()` as the first argument to `CpiContext::new`.

## 1. Missing Signer or Owner Check

### ❌ Vulnerable (EVM Mindset)

Treating a supplied account as the caller or assuming a matching data layout grants authority. Bare `AccountInfo` and `UncheckedAccount` require explicit validation for the properties the instruction relies on. A `/// CHECK:` comment documents the checks and supplies no runtime enforcement.

### ✅ Secure (Anchor Idiomatic)

Use typed state, require an explicit signer, validate the PDA, and bind the stored authority. When an unchecked account is necessary, document and enforce its expected key, owner, data type, and privileges as applicable.

```rust
use anchor_lang::prelude::*;

#[account]
pub struct Settings {
    pub authority: Pubkey,
}

#[derive(Accounts)]
pub struct UpdateSettings<'info> {
    pub authority: Signer<'info>,
    #[account(
        mut,
        seeds = [b"settings", authority.key().as_ref()],
        bump,
        has_one = authority
    )]
    pub settings: Account<'info, Settings>,
}
```

**Review check.** Separate signature, stored authority, runtime owner, and exact account identity in the account matrix. Verify rejection when a relationship fails.

## 2. Stale Account Data After CPI

### ❌ Vulnerable (EVM Mindset)

Using cached deserialized balances or state after a CPI and recording nominal credit without observing receipt. Later logic can act on values older than the runtime account data.

### ✅ Secure (Anchor Idiomatic)

Reload before reading the result. The example accepts a configured legacy-token vault and settles an exact inbound transfer, with the source authority bound to the signer. The mint-scoped configuration must be initialized by trusted governance with the intended canonical vault address.

```rust
use anchor_lang::prelude::*;
use anchor_spl::token::{self, Mint, Token, TokenAccount, TransferChecked};

#[account]
pub struct DepositConfig {
    pub mint: Pubkey,
    pub vault: Pubkey,
}

#[derive(Accounts)]
pub struct ReceiveTokens<'info> {
    pub user: Signer<'info>,
    pub mint: Account<'info, Mint>,
    #[account(seeds = [b"deposits", mint.key().as_ref()], bump, has_one = mint)]
    pub config: Account<'info, DepositConfig>,
    #[account(mut, token::mint = mint, token::authority = user)]
    pub source: Account<'info, TokenAccount>,
    #[account(
        mut,
        address = config.vault,
        token::mint = mint,
        constraint = source.key() != vault.key() @ ReceiptError::AliasedAccounts
    )]
    pub vault: Account<'info, TokenAccount>,
    pub token_program: Program<'info, Token>,
}

pub fn receive_exact(ctx: Context<ReceiveTokens>, amount: u64) -> Result<()> {
    require!(amount > 0, ReceiptError::InvalidReceipt);
    let before = ctx.accounts.vault.amount;
    let transfer = TransferChecked {
        from: ctx.accounts.source.to_account_info(),
        mint: ctx.accounts.mint.to_account_info(),
        to: ctx.accounts.vault.to_account_info(),
        authority: ctx.accounts.user.to_account_info(),
    };
    token::transfer_checked(
        CpiContext::new(ctx.accounts.token_program.to_account_info(), transfer),
        amount,
        ctx.accounts.mint.decimals,
    )?;
    ctx.accounts.vault.reload()?;
    let received = ctx.accounts.vault.amount
        .checked_sub(before)
        .ok_or(ReceiptError::InvalidReceipt)?;
    require_eq!(received, amount, ReceiptError::InvalidReceipt);
    Ok(())
}

#[error_code]
pub enum ReceiptError {
    AliasedAccounts,
    InvalidReceipt,
}
```

**Review check.** Reload only the wrappers whose state changed and is subsequently read. Reborrow zero-copy data after releasing earlier borrows. Verify that credit uses the checked delta.

## 3. Initialization and Re-initialization

### ❌ Vulnerable (EVM Mindset)

Treating `init_if_needed` as a constructor that always runs once. A handler that unconditionally resets authority or lifecycle fields can corrupt existing state. Initializer authorization also matters when a shared address can be created before the intended deployment completes.

### ✅ Secure (Anchor Idiomatic)

Separate initialization from updates. This single-initialization profile is scoped to its signing authority. For shared PDAs use a separate trusted configuration or governance check.

```rust
use anchor_lang::prelude::*;

#[account]
#[derive(InitSpace)]
pub struct Profile {
    pub authority: Pubkey,
    pub bump: u8,
}

#[derive(Accounts)]
pub struct InitializeProfile<'info> {
    #[account(mut)]
    pub authority: Signer<'info>,
    #[account(
        init,
        payer = authority,
        space = 8 + Profile::INIT_SPACE,
        seeds = [b"profile", authority.key().as_ref()],
        bump
    )]
    pub profile: Account<'info, Profile>,
    pub system_program: Program<'info, System>,
}

pub fn initialize_profile(ctx: Context<InitializeProfile>) -> Result<()> {
    ctx.accounts.profile.authority = ctx.accounts.authority.key();
    ctx.accounts.profile.bump = ctx.bumps.profile;
    Ok(())
}
```

**Review check.** If using `init_if_needed`, enable its Cargo feature, model both new and existing states, and preserve established authority and one-time claims. `init` governs an account lifetime. A durable consumed marker is required when closing and recreation cannot reset the business entitlement.

## 4. Duplicate Mutable Accounts

### ❌ Vulnerable (EVM Mindset)

Assuming named source and destination fields are distinct. Aliased mutable roles can invalidate separate debit and credit assumptions and produce conflicting serialization or a self-transfer accounting error.

### ✅ Secure (Anchor Idiomatic)

Reject the alias explicitly when the positions have different semantic roles. This applies to accounting state and any equivalent aliases supplied through additional accounts.

```rust
use anchor_lang::prelude::*;

#[account]
pub struct Position {
    pub authority: Pubkey,
    pub asset: Pubkey,
}

#[derive(Accounts)]
pub struct MovePositionUnits<'info> {
    pub authority: Signer<'info>,
    #[account(
        mut,
        seeds = [b"position", authority.key().as_ref(), from.asset.as_ref()],
        bump,
        has_one = authority
    )]
    pub from: Account<'info, Position>,
    #[account(
        mut,
        seeds = [b"position", to.authority.as_ref(), to.asset.as_ref()],
        bump,
        constraint = from.key() != to.key() @ MoveError::AliasedPositions,
        constraint = from.asset == to.asset @ MoveError::WrongAsset
    )]
    pub to: Account<'info, Position>,
}

#[error_code]
pub enum MoveError {
    AliasedPositions,
    WrongAsset,
}
```

**Review check.** Treat recipient acceptance as a separate business rule if required. Check the exact Anchor version before relying on generated duplicate checks. Later Anchor versions document default duplicate protection for certain wrappers and an explicit opt-in to aliases. Keep semantic key checks for the roles that need them, including loaders and unchecked accounts.

## 5. Arbitrary CPI Program Substitution

### ❌ Vulnerable (EVM Mindset)

Treating a client-selected program account position as a fixed destination. The requested program can receive accounts and effective privileges intended for a different program.

### ✅ Secure (Anchor Idiomatic)

Use a typed `Program` for a single supported program. When supporting multiple programs, bind the validated interface to the selected configuration and account ownership rules.

```rust
use anchor_lang::prelude::*;
use anchor_spl::token::{Mint, Token};

#[derive(Accounts)]
pub struct LegacyTokenBoundary<'info> {
    pub token_program: Program<'info, Token>,
    pub mint: Account<'info, Mint>,
}
```

**Review check.** The example validates the program and mint type. The enclosing instruction still needs source, destination, authority, and settlement checks. Verify a configured third-party executable ID and its upgrade policy when a single built-in type is unavailable.

## 6. Account Closing and Revival

### ❌ Vulnerable (EVM Mindset)

Treating a manual lamport drain as deletion. A zero balance alone leaves questions about data and ownership while later instructions in the same transaction can still supply funding.

### ✅ Secure (Anchor Idiomatic)

Use Anchor `close` on the typed program account and bind both authorization and the rent refund. For the cited Anchor versions, closing assigns the account to the System Program and truncates its data in addition to moving lamports.

```rust
use anchor_lang::prelude::*;

#[account]
pub struct ClaimRecord {
    pub authority: Pubkey,
    pub open_units: u64,
}

#[derive(Accounts)]
pub struct CloseClaim<'info> {
    #[account(mut)]
    pub authority: Signer<'info>,
    #[account(
        mut,
        close = authority,
        seeds = [b"claim", authority.key().as_ref()],
        bump,
        has_one = authority,
        constraint = claim.open_units == 0 @ CloseError::OutstandingUnits
    )]
    pub claim: Account<'info, ClaimRecord>,
}

#[error_code]
pub enum CloseError {
    OutstandingUnits,
}
```

**Review check.** Anchor applies closing on instruction exit. Complete invariants before that point and verify the old data cannot be accepted thereafter. Token accounts use the relevant token program's close instruction and authority conditions. Close semantics alone cannot enforce a durable business ban on recreation.

## 7. Unchecked Arithmetic and Precision Loss

### ❌ Vulnerable (EVM Mindset)

Assuming Solidity 0.8-style checked behavior for ordinary Rust arithmetic or narrowing casts. Runtime behavior depends on the build profile, and early division or truncating conversions can skew settlement.

### ✅ Secure (Anchor Idiomatic)

Use checked operations, preserve precision through intermediate products, and name the rounding direction. Ordinary Rust release behavior may wrap when overflow checks are disabled. Keep release overflow checks enabled as defense in depth.

```rust
use anchor_lang::prelude::*;

pub fn quote_floor(amount: u64, numerator: u64, denominator: u64) -> Result<u64> {
    require!(denominator != 0, QuoteError::ZeroDenominator);
    let product = u128::from(amount)
        .checked_mul(u128::from(numerator))
        .ok_or(QuoteError::Overflow)?;
    let result = product
        .checked_div(u128::from(denominator))
        .ok_or(QuoteError::ZeroDenominator)?;
    u64::try_from(result).map_err(|_| error!(QuoteError::Overflow))
}

#[error_code]
pub enum QuoteError {
    ZeroDenominator,
    Overflow,
}
```

**Review check.** Preserve base units and validate who absorbs rounding. Cover dust, zero divisors, and the largest admitted values. Use saturation only when a capped result is the business rule.

## 8. Rent, Space, and Reallocation

### ❌ Vulnerable (EVM Mindset)

Budgeting `size_of::<T>()` for a Borsh account or counting only dynamic payload bytes. Ignoring allocation funding, input bounds, or growth limits can block writes or misprice state creation.

### ✅ Secure (Anchor Idiomatic)

Allocate for explicit maxima, count the discriminator, and enforce limits when writing. For the default discriminator below, the budget is `8 + 32 + (4 + 24) + (4 + 6 × 8) = 120` bytes.

```rust
use anchor_lang::prelude::*;

const MAX_LABEL_BYTES: usize = 24;
const MAX_ENTRIES: usize = 6;

#[account]
#[derive(InitSpace)]
pub struct BoundedLog {
    pub authority: Pubkey,
    #[max_len(MAX_LABEL_BYTES)]
    pub label: String,
    #[max_len(MAX_ENTRIES)]
    pub entries: Vec<u64>,
}

#[derive(Accounts)]
pub struct AllocateLog<'info> {
    #[account(mut)]
    pub authority: Signer<'info>,
    #[account(
        init,
        payer = authority,
        space = 8 + BoundedLog::INIT_SPACE,
        seeds = [b"log", authority.key().as_ref()],
        bump
    )]
    pub log: Account<'info, BoundedLog>,
    pub system_program: Program<'info, System>,
}

pub fn initialize_log(ctx: Context<AllocateLog>, label: String, entries: Vec<u64>) -> Result<()> {
    validate_log_input(&label, &entries)?;
    ctx.accounts.log.authority = ctx.accounts.authority.key();
    ctx.accounts.log.label = label;
    ctx.accounts.log.entries = entries;
    Ok(())
}

pub fn validate_log_input(label: &str, entries: &[u64]) -> Result<()> {
    require!(
        label.len() <= MAX_LABEL_BYTES && entries.len() <= MAX_ENTRIES,
        SpaceError::CapacityExceeded
    );
    Ok(())
}

#[error_code]
pub enum SpaceError {
    CapacityExceeded,
}
```

**Review check.** `InitSpace` calculates capacity. Apply the bounds before storing data. With `realloc`, derive the new length in the constraint from bounded inputs so the allocation itself is bounded before the handler runs. Set `realloc::payer` and the zeroing strategy, account for rent top-up or refund, and check the target runtime growth limits. In Anchor 0.31+ use the actual discriminator size if the project overrides it.

## 9. Non-Canonical PDA Bump

### ❌ Vulnerable (EVM Mindset)

Treating any validated off-curve address for a seed family as the unique logical identity. A caller-selected valid bump alone does not identify the canonical PDA. Missing a stored bump is acceptable when every use derives canonically.

### ✅ Secure (Anchor Idiomatic)

Use bare `bump` to check the canonical address. Store `ctx.bumps.position` during the authorized initialization if the application needs a saved bump. This example confirms that an existing cached bump still matches canonical derivation.

```rust
use anchor_lang::prelude::*;

#[account]
pub struct SeededPosition {
    pub authority: Pubkey,
    pub position_id: u64,
    pub bump: u8,
}

#[derive(Accounts)]
pub struct ReadPosition<'info> {
    pub authority: Signer<'info>,
    #[account(
        seeds = [
            b"position:v1",
            authority.key().as_ref(),
            &position.position_id.to_le_bytes()
        ],
        bump,
        has_one = authority
    )]
    pub position: Account<'info, SeededPosition>,
}

pub fn verify_cached_bump(ctx: Context<ReadPosition>) -> Result<()> {
    require_eq!(ctx.accounts.position.bump, ctx.bumps.position, SeedError::InvalidBump);
    Ok(())
}

#[error_code]
pub enum SeedError {
    InvalidBump,
}
```

**Review check.** Verify the client seed encoding and all sign/access paths. Use a saved bump constraint only after verifying that the state was created canonically and its bump cannot be reset by an untrusted transition.

## 10. Stack, Compute Units, and Zero Copy

### ❌ Vulnerable (EVM Mindset)

Growing instruction contexts and deserializing large structs without checking the SBF stack or compute budget. A host build can pass while the SBF account parser exceeds its frame budget. Classic SBF toolchains use 4 KiB stack frames, so confirm behavior for the pinned toolchain.

### ✅ Secure (Anchor Idiomatic)

Use `Box<Account<T>>` where moving the deserialized wrapper reduces stack pressure. For large fixed-layout records consider `AccountLoader<T>`. Zero-copy uses C-compatible, padding-safe data and needs a compatible `bytemuck` dependency with derive support.

```rust
use anchor_lang::prelude::*;

#[account]
pub struct BookSettings {
    pub authority: Pubkey,
}

#[account(zero_copy)]
pub struct OrderBook {
    pub authority: [u8; 32],
    pub levels: [[u64; 64]; 16],
}

#[derive(Accounts)]
pub struct InspectBook<'info> {
    pub authority: Signer<'info>,
    #[account(
        seeds = [b"book-settings", authority.key().as_ref()],
        bump,
        has_one = authority
    )]
    pub settings: Box<Account<'info, BookSettings>>,
    #[account(seeds = [b"order-book", settings.key().as_ref()], bump)]
    pub book: AccountLoader<'info, OrderBook>,
}

pub fn inspect_first_level(ctx: Context<InspectBook>) -> Result<u64> {
    let book = ctx.accounts.book.load()?;
    require!(
        book.authority == ctx.accounts.authority.key().to_bytes(),
        BookError::InvalidAuthority
    );
    Ok(book.levels[0][0])
}

#[error_code]
pub enum BookError {
    InvalidAuthority,
}
```

**Review check.** Drop loader borrows before CPI when that CPI needs the account. Measure worst-case CU and inspect SBF build diagnostics. Box allocations do not eliminate every stack cost, especially constraint expansion. For large zero-copy allocation, verify `zero` and `load_init` or a reviewed staged creation plan against owner, signer, and runtime growth limits.

## Sources

- Local source reviewed. SolanaAnchorTutorial lessons 1–3 and 21, and the account-space, PDA profile, token, and escrow examples.
- Anchor checks and layout. [Account constraints](https://www.anchor-lang.com/docs/references/account-constraints) · [Account space](https://www.anchor-lang.com/docs/references/space) · [Zero copy](https://www.anchor-lang.com/docs/features/zero-copy) · [Anchor 0.31 release notes](https://www.anchor-lang.com/docs/updates/release-notes/0-31-0)
- Runtime semantics. [Program-derived addresses](https://solana.com/docs/core/pda) · [Cross-program invocation](https://solana.com/docs/core/cpi)
