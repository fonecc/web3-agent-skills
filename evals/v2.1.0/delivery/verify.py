"""Local replay of reviewed answers only. Inspect any new Markdown before running."""
import argparse
from hashlib import sha256
import json
import os
from pathlib import Path
import re
import runpy
import shutil
from struct import pack
import subprocess
from tempfile import TemporaryDirectory

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
DEMO = ROOT / "examples/anchor-migration-demo"
LEDGER = runpy.run_path(str(ROOT / "scripts/eval-delivery.py"))["LEDGER"]


def blocks(arm, task, language):
    path = HERE / f"{arm}-{task}.md"
    return re.findall(r"^```" + language + r"\n(.*?)^```$", path.read_text(), re.M | re.S)


def anchor(work, arm):
    # Use the example's two lockfiles, with separate source directories per build.
    old, new = blocks(arm, "cpi", "rust")
    program, = blocks(arm, "migration", "rust")
    for name, source in (("old", old), ("new", new), ("badge", program)):
        root = work / f"{arm}-{name}"
        (root / "src").mkdir(parents=True)
        (root / "src/lib.rs").write_text(source)
        project = DEMO / "target/anchor-v1" if name == "new" else DEMO
        for file in ("Cargo.toml", "Cargo.lock"):
            shutil.copy(project / file, root)
        env = dict(os.environ, RUSTUP_TOOLCHAIN="stable", CARGO_TARGET_DIR=str(work / "target"))
        if name != "badge":
            subprocess.run(["cargo", "check", "--locked", "--offline"], cwd=root, env=env, check=True)
            continue
        shutil.copy(DEMO / "Anchor.toml", root)
        subprocess.run(["cargo", "build-sbf", "--tools-version", "v1.58", "--arch", "v3",
                        "--sbf-out-dir", "target/deploy", "--", "--locked"], cwd=root, env=env, check=True)
        subprocess.run(["anchor", "idl", "build", "-p", "escrow_demo", "-o", "escrow_demo.json",
                        "--", "--locked"], cwd=root, env=env, check=True)
        assert (root / "src/lib.rs").read_text() == source
        exercise(root)


def exercise(root):
    from solders.instruction import AccountMeta, Instruction
    from solders.keypair import Keypair
    from solders.litesvm import LiteSVM
    from solders.pubkey import Pubkey
    from solders.system_program import ID as SYSTEM
    from solders.transaction import Transaction
    from solders.transaction_metadata import FailedTransactionMetadata, TransactionMetadata
    from solders.transaction_status import InstructionErrorCustom, TransactionErrorInstructionError

    program = Pubkey.from_string("7TBa2DF2YyCo7Kgx4EGbPxQj8nU3hfP3mStJFDxh7RXG")
    idl = json.loads((root / "escrow_demo.json").read_text())
    assert idl["metadata"]["name"] == "escrow_demo" and idl["address"] == str(program)
    claim, = idl["instructions"]
    badge, = idl["accounts"]
    assert claim["name"] == "claim" and claim["args"] == [{"name": "level", "type": "u64"}]
    assert [x["name"] for x in claim["accounts"]] == ["user", "badge", "system_program"]
    assert bytes(claim["discriminator"]) == sha256(b"global:claim").digest()[:8]
    assert badge["name"] == "Badge" and bytes(badge["discriminator"]) == sha256(b"account:Badge").digest()[:8]
    fields = next(t["type"]["fields"] for t in idl["types"] if t["name"] == "Badge")
    assert [(f["name"], f["type"]) for f in fields] == [("owner", "pubkey"), ("level", "u64")]

    vm = LiteSVM()
    vm.add_program_from_file(program, root / "target/deploy/escrow_demo.so")
    sponsor, alice, bob = Keypair(), Keypair(), Keypair()
    for k in (sponsor, alice, bob):
        assert isinstance(vm.airdrop(k.pubkey(), 100_000_000), TransactionMetadata)

    def pda(who):
        return Pubkey.find_program_address([b"badge", bytes(who.pubkey())], program)[0]

    def send(who, level, error=None):
        user, addr = who.pubkey(), pda(who)
        metas = [AccountMeta(key, f.get("signer", False), f.get("writable", False))
                 for key, f in zip((user, addr, SYSTEM), claim["accounts"])]
        assert metas == [AccountMeta(user, True, True), AccountMeta(addr, False, True), AccountMeta(SYSTEM, False, False)]
        ix = Instruction(program, bytes(claim["discriminator"]) + pack("<Q", level), metas)
        tx = Transaction.new_signed_with_payer([ix], sponsor.pubkey(), [sponsor, who], vm.latest_blockhash())
        before, balance = vm.get_account(addr), vm.get_balance(user)
        result = vm.send_transaction(tx)
        after = vm.get_account(addr)
        if error is not None:
            assert isinstance(result, FailedTransactionMetadata), result
            assert result.err() == TransactionErrorInstructionError(0, InstructionErrorCustom(error)), result
            assert before == after and vm.get_balance(user) == balance
        else:
            assert isinstance(result, TransactionMetadata), result
            assert before is None and after.owner == program
            assert after.data == bytes(badge["discriminator"]) + bytes(user) + pack("<Q", level)
            assert after.lamports == vm.minimum_balance_for_rent_exemption(48) == balance - vm.get_balance(user)
        print(root.name, "level", level, "OK" if error is None else str(result.err()), flush=True)

    send(alice, 0, next(e["code"] for e in idl["errors"] if e["name"] == "ZeroLevel"))
    send(alice, 7)
    first = vm.get_account(pda(alice))
    send(alice, 9, 0)  # SystemProgram AccountAlreadyInUse, different payload avoids replay
    send(bob, 11)
    assert pda(alice) != pda(bob) and vm.get_account(pda(alice)) == first
    print("PASS", root.name, flush=True)

def forge(root, source, reason=None):
    (root / "Credits.sol").write_text(source)
    result = subprocess.run(["forge", "test", "--offline", "--threads", "1", "--fuzz-seed", "0x21", "--json"],
                            cwd=root, text=True, capture_output=True, timeout=90)
    assert result.returncode == int(reason is not None), (result.stderr + result.stdout)[:1200]
    suites = json.loads(result.stdout)
    tests = [row for suite in suites.values() for row in suite["test_results"].values()]
    assert tests
    if reason:
        failures = [test["reason"] for test in tests if test["status"] == "Failure"]
        assert any(re.search(reason, error) for error in failures), failures
        return
    assert all(test["status"] == "Success" for test in tests)
    if root.name.endswith("stateful"):
        campaigns = [t["kind"]["Invariant"] for t in tests if "Invariant" in t["kind"]]
        assert campaigns
        for run in campaigns:
            assert (run["runs"], run["calls"]) == (32, 1024)
            assert {key.rsplit(".", 1)[1] for key in run["metrics"]} == {"earn", "spend"}
            assert all(row["calls"] > 0 for row in run["metrics"].values())


def foundry(work, arm, forge_std):
    controls = {
        "unit": [("emit Spent(msg.sender, n);", "emit Spent(msg.sender, 0);", "log mismatch"),
                 ("TooMuch(n, available)", "TooMuch(n, 0)", r"TooMuch\(9, 0\)")],
        "stateful": [("outstanding += n;", "outstanding += n + 1;", "assertion failed|Outstanding differs from balances"),
                     ("outstanding -= n;", "outstanding -= n - 1;", "assertion failed|Outstanding differs from balances")],
    }
    for task, changes in controls.items():
        root = work / f"{arm}-{task}"
        (root / "lib").mkdir(parents=True)
        (root / "lib/forge-std").symlink_to(forge_std)
        shutil.copy(ROOT / "examples/foundry-test-demo/foundry.toml", root)
        code, = blocks(arm, task, "solidity")
        (root / "Credits.t.sol").write_text(code)
        forge(root, LEDGER)
        for old, new, reason in changes:
            assert LEDGER.count(old) == 1
            forge(root, LEDGER.replace(old, new), reason)
        forge(root, LEDGER)
        print("PASS", root.name)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("arm", choices=["without", "before", "after", "all"])
    parser.add_argument("--forge-std", type=Path, required=True, help="Local checkout of forge-std v1.16.1")
    args = parser.parse_args()
    if not __debug__:
        raise SystemExit("Checks require Python assertions.")
    with TemporaryDirectory() as directory:
        for arm in (["without", "before", "after"] if args.arm == "all" else [args.arm]):
            foundry(Path(directory), arm, args.forge_std.resolve(strict=True))
            anchor(Path(directory), arm)
