#!/bin/sh
# Build the same escrow on Anchor 1.x and replay the 0.31.1 client's instructions.
set -eu
cd "$(dirname "$0")"
if [ ! -f target/idl/escrow_demo.json ] || [ ! -x target/demo-venv/bin/python ]; then
    echo "Run sh examples/anchor-migration-demo/run.sh first to build the client fixture." >&2
    exit 1
fi

mkdir -p target/anchor-v1/src target/anchor-v1/tests target/anchor-v1/target/idl
sed -e 's/=0\.31\.1/=1.2.2/g' -e 's/"token_2022"\]/"token_2022", "solana-v3"]/' \
    Cargo.toml > target/anchor-v1/Cargo.toml
cp anchor-v1.lock target/anchor-v1/Cargo.lock
sed 's/ctx\.accounts\.token_program\.to_account_info()/ctx.accounts.token_program.key()/g' \
    escrow.rs > target/anchor-v1/src/lib.rs
cp tests/space.rs tests/settlement.py target/anchor-v1/tests/
cp target/idl/escrow_demo.json target/anchor-v1/target/idl/

cd target/anchor-v1
cargo test --locked --test space
cargo build-sbf --tools-version v1.58 --arch v3 -- --locked
../demo-venv/bin/python tests/settlement.py
