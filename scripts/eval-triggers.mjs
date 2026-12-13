import { execFile, execFileSync } from 'node:child_process';
import { cp, mkdir, mkdtemp, readFile, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { parseArgs, promisify } from 'node:util';

const { values } = parseArgs({ options: { 'with-descriptions': { type: 'boolean' } } });
const discoveryArgs = values['with-descriptions'] ? ['--disable', 'omit_skill_descriptions'] : [];
const root = fileURLToPath(new URL('../', import.meta.url));
const cases = JSON.parse(await readFile(join(root, 'evals/trigger-cases.json'), 'utf8'));
const run = promisify(execFile);
const model = process.env.EVAL_MODEL || 'gpt-6.2-sol';
const client = execFileSync('codex', ['--version'], { encoding: 'utf8' }).trim();
const installed = new Set(cases.map(row => row.skill));
const startedAt = new Date().toISOString();
const instructions = 'This is a read-only first-turn evaluation. Handle the request with your normal skill discovery and selection. Limit file reads to relevant skill instructions. The project has no implementation files. Stop after initial task intake, before editing, searching for source code, or delegating.';
const fixture = await mkdtemp(join(tmpdir(), 'web3-routing-'));

async function evaluate(row) {
  const cwd = await mkdtemp(join(fixture, 'project-'));
  await mkdir(join(cwd, '.agents'));
  await cp(join(root, 'skills'), join(cwd, '.agents/skills'), { recursive: true });
  const args = ['exec', ...discoveryArgs, '--ephemeral', '--ignore-user-config', '--skip-git-repo-check',
    '--sandbox', 'read-only', '--json', '--model', model, '-c', 'model_reasoning_effort="low"',
    '-c', 'approval_policy="never"', '-c', 'developer_instructions=' + JSON.stringify(instructions), '--', row.prompt];
  try {
    const turn = run('codex', args, { cwd, timeout: 180000, maxBuffer: 8 * 1024 * 1024 });
    turn.child.stdin.end();
    const { stdout } = await turn;
    if (process.env.EVAL_TRACE_DIR) {
      const trace = join(process.env.EVAL_TRACE_DIR, encodeURIComponent(row.id) + '.jsonl');
      await writeFile(trace, stdout, { mode: 0o600 });
    }
    const events = stdout.trim().split('\n').map(line => JSON.parse(line));
    if (!events.some(e => e.type === 'turn.completed') || events.some(e => e.type === 'turn.failed' || e.type === 'error')) {
      throw new Error('Incomplete agent turn');
    }
    const evidence = [];
    for (const { type, item } of events) {
      if (type !== 'item.completed' || item?.type !== 'command_execution') continue;
      for (const match of (item.aggregated_output || '').matchAll(/^---\r?\nname: ([\w-]+)\r?\ndescription: /gm)) {
        if (installed.has(match[1])) evidence.push({ skill: match[1], event: item.id });
      }
    }
    const actual = [...new Set(evidence.map(read => read.skill))].sort();
    const missed = row.expectedSkills.filter(skill => !actual.includes(skill));
    const unexpected = actual.filter(skill => !row.expectedSkills.includes(skill));
    return { id: row.id, expected: row.expectedSkills, actual, missed, unexpected, evidence,
      status: missed.length || unexpected.length ? 'mismatch' : 'pass' };
  } catch (error) {
    return { id: row.id, expected: row.expectedSkills, status: 'unscored', error: String(error.code || error.message).slice(0, 120) };
  }
}

try {
  const results = [];
  for (let i = 0; i < cases.length; i += 3) {
    const batch = await Promise.all(cases.slice(i, i + 3).map(evaluate));
    results.push(...batch);
    for (const row of batch) console.error(row.status, row.id);
  }
  console.log(JSON.stringify({ startedAt, client, model, discoveryArgs, results }, null, 2));
  if (results.some(row => row.status !== 'pass')) process.exitCode = 1;
} finally {
  await rm(fixture, { recursive: true, force: true });
}
