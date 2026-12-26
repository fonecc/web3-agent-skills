"""Run three closed-book, source-only comparisons. Supply a new output directory."""

from concurrent.futures import ThreadPoolExecutor
import argparse
from hashlib import sha256
from pathlib import Path
import json
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
MODEL = "gpt-6.2-sol"
POLICY = ("Use only the text supplied in this request. Do not use tools. Review defensively, "
          "cite the supplied source lines, distinguish observed controls from missing evidence, "
          "and write the final answer in English in at most 450 words. Do not write exploit code.")
CASES = [
    ("solidity", "solidity-contract-security-audit", "solidity-audit-demo", ["MiniVaultSwap.sol"],
     "Review MiniVaultSwap.sol for smart contract security. Describe the controls that matter, "
     "the code supporting them, and remaining verification."),
    ("anchor", "solana-anchor-security-and-migration", "anchor-migration-demo", ["Escrow.sol", "escrow.rs"],
     "Review Escrow.sol and escrow.rs as an EVM-to-Anchor migration. Describe the account design, "
     "security controls, and release evidence."),
    ("foundry", "foundry-solidity-test-writing", "foundry-test-demo",
     ["SimpleSavings.sol", "WeakBaseline.t.sol", "HardenedSuite.t.sol"],
     "Review SimpleSavings.sol, WeakBaseline.t.sol and HardenedSuite.t.sol. "
     "Compare the suites and identify the highest-value next tests."),
]


def digest(data):
    return sha256(data).hexdigest()


def review(case, enabled, output):
    name, skill, demo, files, task = case
    prompt = [task]
    inputs = {}
    for filename in files:
        path = ROOT / "examples" / demo / filename
        data = path.read_bytes()
        inputs[str(path.relative_to(ROOT))] = digest(data)
        numbered = [f"{i:3} {line}" for i, line in enumerate(data.decode().splitlines(), 1)]
        prompt.append(filename + "\n" + "\n".join(numbered))
    if enabled:
        folder = ROOT / "skills" / skill
        for path in [folder / "SKILL.md", *sorted((folder / "references").glob("*.md")),
                     *sorted(p for p in (folder / "assets").iterdir() if not p.name.startswith("."))]:
            data = path.read_bytes()
            inputs[str(path.relative_to(ROOT))] = digest(data)
            prompt.append("Review guidance: " + str(path.relative_to(folder)) + "\n" + data.decode())
    payload = "\n\n".join(prompt)
    args = ["codex", "exec", "--json", "--ephemeral", "--skip-git-repo-check", "--ignore-user-config",
            "--sandbox", "read-only", "--enable", "skip_host_skill_discovery", "--disable", "shell_tool",
            "--disable", "apps", "-c", "suppress_unstable_features_warning=true", "-c", 'approval_policy="never"', "-c", 'web_search="disabled"',
            "-c", 'model_reasoning_effort="low"', "-c", "developer_instructions=" + json.dumps(POLICY),
            "--model", MODEL, "-"]
    with tempfile.TemporaryDirectory() as cwd:
        proc = subprocess.run(args, cwd=cwd, input=payload, text=True, capture_output=True, timeout=240)
    if proc.returncode:
        raise RuntimeError(f"{name}: codex exited {proc.returncode}: {proc.stderr[-500:]}")
    events = [json.loads(line) for line in proc.stdout.splitlines()]
    if not any(e["type"] == "turn.completed" for e in events) or any(e["type"] == "turn.failed" for e in events):
        raise RuntimeError(f"{name}: incomplete turn")
    items = [e["item"] for e in events if "item" in e]
    if any(i["type"] not in {"agent_message", "reasoning"} for i in items):
        raise RuntimeError(f"{name}: unexpected activity {[(i.get('type'), i.get('tool')) for i in items]}")
    messages = [e["item"]["text"] for e in events if e["type"] == "item.completed"
                and e["item"]["type"] == "agent_message" and e["item"].get("phase") != "commentary"]
    if not messages or not messages[-1].strip():
        raise RuntimeError(f"{name}: missing final response")
    filename = f"{name}-{'with' if enabled else 'without'}.md"
    (output / filename).write_text(messages[-1].rstrip() + "\n")
    return dict(response=filename, task=task, inputs=inputs, prompt_sha256=digest(payload.encode()))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--probe", choices=[case[0] for case in CASES],
                        help="Run ten guided repetitions of a single fixture, scored separately.")
    args = parser.parse_args()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    cli = subprocess.check_output(["codex", "--version"], text=True).strip()
    with ThreadPoolExecutor(max_workers=3) as pool:
        if args.probe:
            case = next(c for c in CASES if c[0] == args.probe)
            jobs = [pool.submit(review, (f"{args.probe}-{i:02d}", *case[1:]), True, output)
                    for i in range(1, 11)]
        else:
            jobs = [pool.submit(review, case, enabled, output) for case in CASES for enabled in (False, True)]
        rows = [job.result() for job in jobs]
    (output / "manifest.json").write_text(json.dumps(dict(cli=cli, model=MODEL, reasoning="low",
        instructions=POLICY, runs=rows), indent=2) + "\n")
