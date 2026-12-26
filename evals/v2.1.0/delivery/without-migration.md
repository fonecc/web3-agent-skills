```rust
use anchor_lang::prelude::*;

declare_id!("7TBa2DF2YyCo7Kgx4EGbPxQj8nU3hfP3mStJFDxh7RXG");

#[program]
pub mod escrow_demo {
    use super::*;

    pub fn claim(ctx: Context<Claim>, level: u64) -> Result<()> {
        require!(level != 0, BadgeError::ZeroLevel);

        let badge = &mut ctx.accounts.badge;
        badge.owner = ctx.accounts.user.key();
        badge.level = level;

        Ok(())
    }
}

#[derive(Accounts)]
pub struct Claim<'info> {
    #[account(mut)]
    pub user: Signer<'info>,

    #[account(
        init,
        payer = user,
        space = 8 + Badge::INIT_SPACE,
        seeds = [b"badge", user.key().as_ref()],
        bump
    )]
    pub badge: Account<'info, Badge>,

    pub system_program: Program<'info, System>,
}

#[account]
#[derive(InitSpace)]
pub struct Badge {
    pub owner: Pubkey,
    pub level: u64,
}

#[error_code]
pub enum BadgeError {
    #[msg("Badge level must be greater than zero.")]
    ZeroLevel,
}
```
