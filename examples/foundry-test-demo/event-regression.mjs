// Run from any directory. All builds and the single event change stay in a temporary copy.
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { copyFileSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

const demo = fileURLToPath(new URL('./', import.meta.url));
const work = mkdtempSync(join(tmpdir(), 'savings-event-'));
const eventTest = 'test_Withdraw_WhenAmountEqualsCap_EmitsAndPaysExactAmount';
const weakTests = ['testDeposit()', 'testWithdrawReverts()'];

function test(args, expectedExit, reportMetrics = false) {
  const result = spawnSync('forge', ['test', '--json', ...args], {
    cwd: work,
    encoding: 'utf8',
    env: { ...process.env, SAVINGS_REPORT_METRICS: String(reportMetrics) },
  });
  if (result.error) throw result.error;
  assert.equal(result.status, expectedExit, result.stderr + result.stdout);
  return Object.values(JSON.parse(result.stdout)).flatMap(suite => Object.entries(suite.test_results));
}

function reportCampaign({ runs, calls, metrics }) {
  const records = readFileSync(join(work, 'handler-metrics.jsonl'), 'utf8').trim().split(/\r?\n/).map(line => JSON.parse(line));
  // Forge 1.7.1 can replay a successful sequence for its trace after collecting metrics.
  assert.ok(records.length === runs || records.length === runs + 1, 'unexpected afterInvariant count');
  const campaign = records.slice(0, runs);
  let totalAttempts = 0;
  for (const action of ['deposit', 'withdraw']) {
    let attempts = 0;
    let successes = 0;
    let skips = 0;
    for (const record of campaign) {
      const tried = record[action + 'Attempts'];
      const completed = record[action + 'Successes'];
      const skipped = record[action + 'Skips'];
      assert.ok([tried, completed, skipped].every(n => Number.isSafeInteger(n) && n >= 0), 'invalid handler count');
      assert.equal(tried, completed + skipped, action + ' count mismatch');
      attempts += tried;
      successes += completed;
      skips += skipped;
    }
    assert.equal(attempts, metrics['HardenedSuite.t.sol:SavingsHandler.' + action].calls);
    assert.ok(successes > 0, action + ' never succeeded during the campaign');
    console.log('%s: %d attempts = %d successful transitions + %d skips', action, attempts, successes, skips);
    totalAttempts += attempts;
  }
  assert.equal(totalAttempts, calls);
  console.log('Reconciled %d invariant calls across %d runs (setup and exits excluded).', calls, runs);
}

try {
  for (const file of ['SimpleSavings.sol', 'WeakBaseline.t.sol', 'HardenedSuite.t.sol', 'foundry.toml']) {
    copyFileSync(join(demo, file), join(work, file));
  }
  if (existsSync(join(demo, 'lib/forge-std/src/Test.sol'))) {
    mkdirSync(join(work, 'lib'));
    symlinkSync(join(demo, 'lib/forge-std'), join(work, 'lib/forge-std'), 'dir');
  } else {
    const setup = spawnSync('git', ['clone', '--quiet', '--depth', '1', '--branch', 'v1.16.1',
      'https://github.com/foundry-rs/forge-std.git', 'lib/forge-std'],
      { cwd: work, stdio: 'inherit' });
    if (setup.error) throw setup.error;
    assert.equal(setup.status, 0, 'forge-std installation failed');
  }

  const config = join(work, 'foundry.toml');
  writeFileSync(config, readFileSync(config, 'utf8').replace('[profile.default]',
    '[profile.default]\nfs_permissions = [{ access = "write", path = "./handler-metrics.jsonl" }]'));
  const original = test(['--match-contract', '^(WeakBaseline|HardenedSuite|SavingsInvariantSuite)$'], 0, true);
  assert.ok(original.every(([, row]) => row.status === 'Success'), 'original suite must pass');
  for (const name of [...weakTests, eventTest + '()', 'test_Handler_WhenNoActorIsEligible_CountsSkips()', 'invariant_SavingsAreSolventAndConserved()']) {
    assert.ok(original.some(([key]) => key === name), 'missing original test ' + name);
  }
  console.log('Original: %d tests passed, including the withdrawal event and stateful invariant.', original.length);

  const invariant = original.find(([name]) => name === 'invariant_SavingsAreSolventAndConserved()')[1];
  reportCampaign(invariant.kind.Invariant);

  const file = join(work, 'SimpleSavings.sol');
  const source = readFileSync(file, 'utf8');
  const statement = 'emit Withdrawn(msg.sender, amount);';
  assert.equal(source.split(statement).length, 2, 'expected exactly one withdrawal event emission');
  writeFileSync(file, source.replace(statement, 'emit Withdrawn(msg.sender, 0);'));

  const weak = test(['--match-contract', '^WeakBaseline$'], 0);
  assert.deepEqual(weak.map(([name]) => name).sort(), weakTests);
  assert.ok(weak.every(([, row]) => row.status === 'Success'));
  console.log('Changed event: both weak tests still pass.');

  const hardened = test(['--match-contract', '^HardenedSuite$', '--match-test', eventTest], 1);
  assert.equal(hardened.length, 1);
  const [[name, row]] = hardened;
  assert.equal(name, eventTest + '()');
  assert.equal(row.status, 'Failure');
  assert.match(row.reason, /log mismatch at param 1:.*got=0x0+\b/i);
  console.log('Changed event: %s caught the incorrect amount.\n%s', name, row.reason);
} finally {
  rmSync(work, { recursive: true, force: true });
}
