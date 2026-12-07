#!/bin/sh
set -eu
cd "$(dirname "$0")"
cargo test --locked --test space
cargo build-sbf --tools-version v1.58 --arch v3 -- --locked
mkdir -p target/idl
RUSTUP_TOOLCHAIN="${RUSTUP_TOOLCHAIN:-stable}" anchor idl build -p escrow_demo -o target/idl/escrow_demo.json -- --locked
python3 -m venv target/demo-venv
target/demo-venv/bin/python -m pip install --disable-pip-version-check 'solders==0.29.0'
target/demo-venv/bin/python tests/settlement.py
