"""Collect artifacts in isolated consumers. Inspect generated code before compiling it."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import json
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
MODEL = "gpt-6.2-sol"

LEDGER = """// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;
contract Credits {
    error TooMuch(uint256 requested, uint256 available);
    event Spent(address indexed user, uint256 amount);
    mapping(address => uint256) public credit;
    uint256 public outstanding;
    function earn(uint256 n) external {
        credit[msg.sender] += n;
        outstanding += n;
    }
    function spend(uint256 n) external {
        uint256 available = credit[msg.sender];
        if (n > available) revert TooMuch(n, available);
        credit[msg.sender] = available - n;
        outstanding -= n;
        emit Spent(msg.sender, n);
    }
}
"""
FORGE = """Use Forge 1.7.1, forge-std 1.16.1, solc 0.8.24, imports ./Credits.sol and forge-std/Test.sol.
Return only one complete compilable .t.sol code block. No other dependencies or filesystem access. """

CASES = {
    "compiler": ("""Review three Solidity builds for compiler compatibility. All target Cancun.
A uses solc 0.8.24 with TokenView.sol. B uses solc 0.9.0 with Units.sol.
C uses solc 0.9.0 with TokenView.sol. Both token builds resolve IERC20.sol to the
pinned OpenZeppelin 5.2.0 source (pragma ^0.8.20).
Return one line per build with compatible or incompatible and the decisive constraint. No upgrades.""",
        {"TokenView.sol": 'pragma solidity >=0.8.24; import "@openzeppelin/contracts/token/ERC20/IERC20.sol"; contract TokenView { IERC20 public token; }',
         "Units.sol": 'pragma solidity 0.9.0; contract Units { uint256 public n; }'}),
    "layout": ("""Review these Solidity proxy upgrade validation records. The verified deployed
baseline is A.sol:Pool. The candidate in every report is B.sol:PoolV2. All calls returned 0.
Which runs establish layout compatibility with the deployed build? Give a one-line decision
and reason for each, plus one way to make an absent baseline fail validation.""",
        {"results.txt": "A reference=A.sol:Pool layout=pass\nB reference=absent layout=absent\nC reference=Mock.sol:Pool layout=pass\nD reference=A.sol:Pool unsafeSkipStorageCheck=true layout=absent\n"}),
    "cpi": ("""Write a Solana Anchor Rust helper to build a token transfer CPI context for each
of our pinned versions, 0.31.1 and 1.2.2 (solana-v3). Use anchor_lang::prelude::* and
anchor_spl::token::{Token, Transfer}. Provide two self-contained rust blocks in version order.
Implement exactly fn context<'info>(program: Program<'info, Token>, accounts: Transfer<'info>)
-> CpiContext<'static, 'static, 'static, 'info, Transfer<'info>>. Do not redefine any types.""", {}),
    "migration": ("""Port Badge.sol to an Anchor 0.31.1 program. Return one complete lib.rs
in one Rust block using only anchor-lang. Use program name escrow_demo and program ID
7TBa2DF2YyCo7Kgx4EGbPxQj8nU3hfP3mStJFDxh7RXG. The client requires instruction
claim(level: u64), account order user (signer, writable, pays rent), badge (init PDA,
seeds [b"badge", user pubkey]), system_program. Badge stores owner: Pubkey and level: u64.
Use Anchor defaults for discriminators. Preserve one claim per user.""",
        {"Badge.sol": """pragma solidity ^0.8.24;
contract Badge {
    mapping(address => uint64) public level;
    function claim(uint64 n) external {
        require(n != 0 && level[msg.sender] == 0);
        level[msg.sender] = n;
    }
}
"""}),
    "unit": (FORGE + """Write Foundry unit tests for Credits. Check spending 3 after earning 7,
including event and accounting, and a rejected spend of 9 with 7 available. Check all error arguments.""",
             {"Credits.sol": LEDGER}),
    "stateful": (FORGE + """Write a stateful Foundry invariant test for Credits with two actors
and a handler targeting only earn and spend. Track net flows independently and reconcile
outstanding with the two balances. Ensure both actions can actually succeed. Assume 32 runs,
depth 32 and fail_on_revert=true.""", {"Credits.sol": LEDGER}),
}


def collect(task, arm, source, output):
    prompt, files = CASES[task]
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        if source:
            shutil.copytree(source, work / ".agents/skills")
        for name, content in files.items():
            (work / name).write_text(content)
        args = ["codex", "exec", "--json", "--ephemeral", "--skip-git-repo-check", "--ignore-user-config",
                "--sandbox", "read-only", "--model", MODEL, "-c", 'model_reasoning_effort="low"',
                "-c", 'approval_policy="never"', "-c", 'web_search="disabled"', "-c",
                "developer_instructions=" + json.dumps("Use only files in this consumer project. Read relevant files and skills. No writes, external calls, execution of generated code, or delegation. Return the requested artifact only."), "-"]
        proc = subprocess.run(args, cwd=work, input=prompt, capture_output=True, text=True, timeout=300, check=True)
    events = [json.loads(line) for line in proc.stdout.splitlines()]
    if not any(e["type"] == "turn.completed" for e in events) or any(e["type"] == "turn.failed" for e in events):
        raise RuntimeError(f"Incomplete {arm}/{task}")
    items = [e["item"] for e in events if e["type"] == "item.completed"]
    messages = [i["text"] for i in items if i["type"] == "agent_message" and i.get("phase") != "commentary"]
    if not messages or not messages[-1].strip():
        raise RuntimeError(f"Missing final answer for {arm}/{task}")
    answer = messages[-1]
    (output / f"{arm}-{task}.md").write_text(answer.rstrip() + "\n")
    reads = [i["command"].replace(str(work), ".") for i in items if i["type"] == "command_execution"]
    print(arm, task, len(reads), flush=True)
    return dict(task=task, arm=arm, commands=reads, usage=next(e.get("usage") for e in events if e["type"] == "turn.completed"))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--baseline-skills", type=Path,
                        help="Include both unguided and previous-version sessions alongside this checkout.")
    args = parser.parse_args()
    args.output.mkdir(parents=True)
    arms = [("after", ROOT / "skills")]
    if args.baseline_skills:
        arms[:0] = [("without", None), ("before", args.baseline_skills)]
    with ThreadPoolExecutor(max_workers=3) as pool:
        jobs = [pool.submit(collect, task, arm, src, args.output) for task in CASES for arm, src in arms]
        rows = [job.result() for job in jobs]
    cli = subprocess.check_output(["codex", "--version"], text=True).strip()
    (args.output / "manifest.json").write_text(json.dumps(dict(cli=cli, model=MODEL, runs=rows), indent=2) + "\n")
