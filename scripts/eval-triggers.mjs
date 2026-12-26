import { execFile, execFileSync } from 'node:child_process';
import { cp, mkdir, mkdtemp, readFile, readdir, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { setTimeout as delay } from 'node:timers/promises';
import { fileURLToPath } from 'node:url';
import { parseArgs, promisify } from 'node:util';

const { values } = parseArgs({ options: {
  'with-descriptions': { type: 'boolean' },
  'extended': { type: 'string' }, // directory containing the five peer skill entries
} });
const discoveryArgs = values['with-descriptions'] ? ['--disable', 'omit_skill_descriptions'] : [];
const root = fileURLToPath(new URL('../', import.meta.url));
const suite = values.extended ? 'trigger-extended.json' : 'trigger-cases.json';
const cases = JSON.parse(await readFile(join(root, 'evals', suite), 'utf8'));
const run = promisify(execFile);
const model = process.env.EVAL_MODEL || 'gpt-6.2-sol';
const client = execFileSync('codex', ['--version'], { encoding: 'utf8' }).trim();
const entries = await readdir(join(root, 'skills'), { withFileTypes: true });
const installed = new Set(entries.filter(entry => entry.isDirectory()).map(entry => entry.name));
const peers = ['solana-dev', 'eth-to-sol', 'develop-secure-contracts', 'setup-solidity-contracts', 'upgrade-solidity-contracts'];
const startedAt = new Date().toISOString();
const instructions = 'This is a read-only first-turn evaluation. Handle the request with your normal skill discovery and selection. Limit file reads to relevant skill instructions. The project has no implementation files. Stop after initial task intake, before editing, searching for source code, or delegating.';
const fixture = await mkdtemp(join(tmpdir(), 'web3-routing-'));

async function evaluate(row, suffix = '') {
  const cwd = await mkdtemp(join(fixture, 'project-'));
  await mkdir(join(cwd, '.agents'));
  await cp(join(root, 'skills'), join(cwd, '.agents/skills'), { recursive: true });
  if (row.peers) {
    for (const peer of peers) {
      await cp(join(values.extended, peer, 'SKILL.md'), join(cwd, '.agents/skills', peer, 'SKILL.md'));
    }
  }
  for (const source of row.sources || []) {
    await cp(join(root, 'examples', source), join(cwd, source.split('/').at(-1)));
  }
  const scope = row.sources
    ? 'This is a read-only first-turn evaluation. Handle the request with your normal skill discovery and selection. You may inspect the supplied project files. Stop after initial task intake, before editing or delegating.'
    : instructions;
  const args = ['exec', ...discoveryArgs, '--ephemeral', '--ignore-user-config', '--skip-git-repo-check',
    '--sandbox', 'read-only', '--json', '--model', model, '-c', 'model_reasoning_effort="low"',
    '-c', 'approval_policy="never"', '-c', 'developer_instructions=' + JSON.stringify(scope), '--', row.prompt];
  try {
    const turn = run('codex', args, { cwd, timeout: 180000, maxBuffer: 8 * 1024 * 1024 });
    turn.child.stdin.end();
    const result = await turn.catch(error => error);
    const { stdout = '', stderr = '' } = result;
    if (process.env.EVAL_TRACE_DIR) {
      const trace = join(process.env.EVAL_TRACE_DIR, encodeURIComponent(row.id) + suffix + '.jsonl');
      await writeFile(trace, stdout, { mode: 0o600 });
    }
    const limited = /429 Too Many Requests/i;
    if (result instanceof Error && (limited.test(stderr) || limited.test(stdout))) {
      throw new Error('Rate limited (429)');
    }
    if (result instanceof Error) throw result;
    const events = stdout.trim().split('\n').map(line => JSON.parse(line));
    if (events.some(e => e.type === 'error' && limited.test(e.message))) throw new Error('Rate limited (429)');
    if (!events.some(e => e.type === 'turn.completed') || events.some(e => e.type === 'turn.failed' || e.type === 'error')) {
      throw new Error('Incomplete agent turn');
    }
    const evidence = [];
    for (const { type, item } of events) {
      if (type !== 'item.completed' || item?.type !== 'command_execution') continue;
      for (const match of (item.aggregated_output || '').matchAll(/^---\r?\nname: ([\w-]+)\r?\ndescription: /gm)) {
        if (installed.has(match[1]) || (row.peers && peers.includes(match[1]))) evidence.push({ skill: match[1], event: item.id });
      }
    }
    const reads = [...new Set(evidence.map(read => read.skill))].sort();
    const actual = reads.filter(name => installed.has(name));
    const missed = row.expectedSkills.filter(skill => !actual.includes(skill));
    const unexpected = actual.filter(skill => !row.expectedSkills.includes(skill));
    return { id: row.id, expected: row.expectedSkills, actual, missed, unexpected, evidence,
      ...(row.peers && { peerLoads: reads.filter(name => peers.includes(name)) }),
      status: missed.length || unexpected.length ? 'mismatch' : 'pass' };
  } catch (error) {
    return { id: row.id, expected: row.expectedSkills, status: 'unscored', error: String(error.code || error.message).slice(0, 120) };
  }
}

try {
  const results = [];
  for (let i = 0; i < cases.length; i += 3) {
    const group = cases.slice(i, i + 3);
    const batch = await Promise.all(group.map(row => evaluate(row)));
    // Keep the strict trace rule. Retry only rate-limited turns, once in a fresh project.
    if (batch.some(row => row.error === 'Rate limited (429)')) {
      console.error('Rate limited. Waiting 30 seconds before serial retries.');
      await delay(30000);
      for (const [index, row] of batch.entries()) {
        if (row.error !== 'Rate limited (429)') continue;
        batch[index] = { ...await evaluate(group[index], '-retry'), retryReason: row.error };
      }
    }
    results.push(...batch);
    for (const row of batch) console.error(row.status, row.id);
  }
  console.log(JSON.stringify({ startedAt, client, model, discoveryArgs, results }, null, 2));
  if (results.some(row => row.status !== 'pass')) process.exitCode = 1;
} finally {
  await rm(fixture, { recursive: true, force: true });
}
