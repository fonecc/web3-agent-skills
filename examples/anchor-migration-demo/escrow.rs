use anchor_lang::prelude::*;
use anchor_spl::token::{self, CloseAccount, Mint, Token, TokenAccount, TransferChecked};

// Illustrative program ID. A local Anchor project supplies its own deployment identity.
declare_id!("7TBa2DF2YyCo7Kgx4EGbPxQj8nU3hfP3mStJFDxh7RXG");

#[program]
pub mod escrow_demo {
    use super::*;

    pub fn initialize(ctx: Context<Initialize>, escrow_id: u64, amount: u64) -> Result<()> {
        require!(amount > 0, EscrowError::InvalidTerms);
        let transfer = TransferChecked {
            from: ctx.accounts.source.to_account_info(),
            mint: ctx.accounts.mint.to_account_info(),
            to: ctx.accounts.vault.to_account_info(),
            authority: ctx.accounts.payer.to_account_info(),
        };
        let before = ctx.accounts.vault.amount;
        token::transfer_checked(
            CpiContext::new(ctx.accounts.token_program.to_account_info(), transfer),
            amount,
            ctx.accounts.mint.decimals,
        )?;
        ctx.accounts.vault.reload()?;
        let received = ctx
            .accounts
            .vault
            .amount
            .checked_sub(before)
            .ok_or(EscrowError::InexactTransfer)?;
        require_eq!(received, amount, EscrowError::InexactTransfer);
        ctx.accounts.escrow.set_inner(EscrowState {
            escrow_id,
            payer: ctx.accounts.payer.key(),
            beneficiary: ctx.accounts.beneficiary.key(),
            mint: ctx.accounts.mint.key(),
            vault: ctx.accounts.vault.key(),
            amount: received,
            settled: false,
        });
        Ok(())
    }

    pub fn settle(ctx: Context<Settle>, release: bool) -> Result<()> {
        require!(!ctx.accounts.escrow.settled, EscrowError::AlreadySettled);
        let escrow = &ctx.accounts.escrow;
        let (actor, recipient) = if release {
            (escrow.payer, escrow.beneficiary)
        } else {
            (escrow.beneficiary, escrow.payer)
        };
        require_keys_eq!(ctx.accounts.actor.key(), actor, EscrowError::WrongActor);
        require_keys_eq!(
            ctx.accounts.destination.owner,
            recipient,
            EscrowError::WrongDestination
        );

        let amount = ctx.accounts.vault.amount;
        require!(amount >= escrow.amount, EscrowError::InexactTransfer);
        let destination_before = ctx.accounts.destination.amount;
        let id = escrow.escrow_id.to_le_bytes();
        let bump = [ctx.bumps.escrow];
        let seeds: &[&[u8]] = &[
            b"escrow:v1",
            escrow.payer.as_ref(),
            escrow.beneficiary.as_ref(),
            escrow.mint.as_ref(),
            &id,
            &bump,
        ];
        let signer = &[seeds];
        let authority = escrow.to_account_info();
        let program = ctx.accounts.token_program.to_account_info();
        token::transfer_checked(
            CpiContext::new_with_signer(
                program.clone(),
                TransferChecked {
                    from: ctx.accounts.vault.to_account_info(),
                    mint: ctx.accounts.mint.to_account_info(),
                    to: ctx.accounts.destination.to_account_info(),
                    authority: authority.clone(),
                },
                signer,
            ),
            amount,
            ctx.accounts.mint.decimals,
        )?;
        ctx.accounts.vault.reload()?;
        ctx.accounts.destination.reload()?;
        let received = ctx
            .accounts
            .destination
            .amount
            .checked_sub(destination_before)
            .ok_or(EscrowError::InexactTransfer)?;
        require_eq!(received, amount, EscrowError::InexactTransfer);
        require_eq!(ctx.accounts.vault.amount, 0, EscrowError::InexactTransfer);
        token::close_account(CpiContext::new_with_signer(
            program,
            CloseAccount {
                account: ctx.accounts.vault.to_account_info(),
                destination: ctx.accounts.payer.to_account_info(),
                authority,
            },
            signer,
        ))?;
        // Retain the state PDA so the same logical ID cannot be initialized again.
        ctx.accounts.escrow.settled = true;
        Ok(())
    }
}

#[account]
#[derive(InitSpace)]
pub struct EscrowState {
    pub escrow_id: u64,
    pub payer: Pubkey,
    pub beneficiary: Pubkey,
    pub mint: Pubkey,
    pub vault: Pubkey,
    pub amount: u64,
    pub settled: bool,
}

#[derive(Accounts)]
#[instruction(escrow_id: u64)]
pub struct Initialize<'info> {
    #[account(mut)]
    pub payer: Signer<'info>,
    #[account(
        constraint = beneficiary.key() != payer.key() @ EscrowError::InvalidTerms,
        constraint = beneficiary.key() != Pubkey::default() @ EscrowError::InvalidTerms
    )]
    pub beneficiary: SystemAccount<'info>,
    pub mint: Account<'info, Mint>,
    #[account(
        init,
        payer = payer,
        space = 8 + EscrowState::INIT_SPACE,
        seeds = [
            b"escrow:v1", payer.key().as_ref(), beneficiary.key().as_ref(),
            mint.key().as_ref(), &escrow_id.to_le_bytes()
        ],
        bump
    )]
    pub escrow: Account<'info, EscrowState>,
    #[account(
        init,
        payer = payer,
        seeds = [b"escrow-vault:v1", escrow.key().as_ref()],
        bump,
        token::mint = mint,
        token::authority = escrow
    )]
    pub vault: Account<'info, TokenAccount>,
    #[account(
        mut,
        token::mint = mint,
        token::authority = payer,
        constraint = source.key() != vault.key() @ EscrowError::AliasedAccounts
    )]
    pub source: Account<'info, TokenAccount>,
    pub token_program: Program<'info, Token>,
    pub system_program: Program<'info, System>,
}

#[derive(Accounts)]
pub struct Settle<'info> {
    pub actor: Signer<'info>,
    #[account(mut, address = escrow.payer)]
    pub payer: SystemAccount<'info>,
    pub mint: Account<'info, Mint>,
    #[account(
        mut,
        seeds = [
            b"escrow:v1", escrow.payer.as_ref(), escrow.beneficiary.as_ref(),
            mint.key().as_ref(), &escrow.escrow_id.to_le_bytes()
        ],
        bump,
        has_one = mint,
        has_one = vault
    )]
    pub escrow: Account<'info, EscrowState>,
    #[account(
        mut,
        seeds = [b"escrow-vault:v1", escrow.key().as_ref()],
        bump,
        token::mint = mint,
        token::authority = escrow
    )]
    pub vault: Account<'info, TokenAccount>,
    #[account(
        mut,
        token::mint = mint,
        constraint = destination.key() != vault.key() @ EscrowError::AliasedAccounts
    )]
    pub destination: Account<'info, TokenAccount>,
    pub token_program: Program<'info, Token>,
}

#[error_code]
pub enum EscrowError {
    InvalidTerms,
    InexactTransfer,
    AliasedAccounts,
    AlreadySettled,
    WrongActor,
    WrongDestination,
}
