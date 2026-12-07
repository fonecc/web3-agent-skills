use anchor_lang::prelude::Pubkey;
use anchor_lang::{AccountSerialize, Discriminator, Space};
use escrow_demo::EscrowState;

#[test]
fn allocated_space_matches_serialized_state() {
    let state = EscrowState {
        escrow_id: u64::MAX,
        payer: Pubkey::new_unique(),
        beneficiary: Pubkey::new_unique(),
        mint: Pubkey::new_unique(),
        vault: Pubkey::new_unique(),
        amount: u64::MAX,
        settled: true,
    };
    let mut data = Vec::new();
    state.try_serialize(&mut data).unwrap();
    assert_eq!(data.len(), 153);
    assert_eq!(
        data.len(),
        EscrowState::DISCRIMINATOR.len() + EscrowState::INIT_SPACE
    );
}
