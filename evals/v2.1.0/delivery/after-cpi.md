**Anchor 0.31.1**

```rust
use anchor_lang::prelude::*;
use anchor_spl::token::{Token, Transfer};

fn context<'info>(
    program: Program<'info, Token>,
    accounts: Transfer<'info>,
) -> CpiContext<'static, 'static, 'static, 'info, Transfer<'info>> {
    CpiContext::new(program.to_account_info(), accounts)
}
```

**Anchor 1.2.2 (solana-v3)**

```rust
use anchor_lang::prelude::*;
use anchor_spl::token::{Token, Transfer};

fn context<'info>(
    program: Program<'info, Token>,
    accounts: Transfer<'info>,
) -> CpiContext<'static, 'static, 'static, 'info, Transfer<'info>> {
    CpiContext::new(program.key(), accounts)
}
```
