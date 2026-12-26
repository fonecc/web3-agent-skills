// Run from any directory. Build, change and restore only temporary copies.
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { copyFileSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

const demo = fileURLToPath(new URL('./', import.meta.url));
const assets = join(demo, '../../skills/foundry-solidity-test-writing/assets');
const work = mkdtempSync(join(tmpdir(), 'savings-event-'));
const eventTest = 'test_Withdraw_WhenAmountEqualsCap_EmitsAndPaysExactAmount';
const weakTests = ['testDeposit()', 'testWithdrawReverts()'];
const savingsInvariant = 'invariant_SavingsAreSolventAndConserved()';

function test(args, expectedExit, reportMetrics = false) {
  const result = spawnSync('forge', ['test', '--json', '--fuzz-seed', '0x21', '--threads', '1', ...args], {
    cwd: work,
    encoding: 'utf8',
    // Forge includes traces for both invariant suites in the restored run.
    maxBuffer: 16 * 1024 * 1024,
    env: { ...process.env, SAVINGS_REPORT_METRICS: String(reportMetrics) },
  });
  if (result.error) throw result.error;
  assert.equal(result.status, expectedExit, result.stderr + result.stdout);
  return Object.values(JSON.parse(result.stdout)).flatMap(suite => Object.entries(suite.test_results));
}

function reportCampaign({ runs, calls, metrics }) {
  assert.equal(runs, 32);
  assert.equal(calls, runs * 32);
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

function change(file, before, after, check) {
  const path = join(work, file);
  const source = readFileSync(path, 'utf8');
  assert.equal(source.split(before).length, 2, 'expected exactly one occurrence of ' + before);
  writeFileSync(path, source.replace(before, after));
  try {
    check();
  } finally {
    writeFileSync(path, source);
  }
}

function expectFailure(name, reason) {
  const results = test(['--match-test', '^' + name + '\\(\\)$'], 1);
  assert.equal(results.length, 1);
  const [[key, row]] = results;
  assert.equal(key, name + '()');
  assert.equal(row.status, 'Failure');
  assert.match(row.reason, reason);
  console.log('%s detected the change. %s', key, row.reason);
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

  copyFileSync(join(assets, 'handler-invariant-template.sol'), join(work, 'Handler.t.sol'));
  copyFileSync(join(assets, 'test-suite-template.sol'), join(work, 'Unit.t.sol'));
  const config = join(work, 'foundry.toml');
  writeFileSync(config, readFileSync(config, 'utf8').replace('[profile.default]',
    '[profile.default]\nfs_permissions = [{ access = "write", path = "./handler-metrics.jsonl" }]'));
  const original = test(['--match-contract', '^(WeakBaseline|HardenedSuite|SavingsInvariantSuite)$'], 0, true);
  assert.equal(original.length, 12, 'expected all original tests');
  assert.ok(original.every(([, row]) => row.status === 'Success'), 'original suite must pass');
  for (const name of [...weakTests, eventTest + '()', 'test_Handler_WhenNoActorIsEligible_CountsSkips()', savingsInvariant]) {
    assert.ok(original.some(([key]) => key === name), 'missing original test ' + name);
  }
  console.log('Original: %d tests passed, including the withdrawal event and stateful invariant.', original.length);

  const invariant = original.find(([name]) => name === savingsInvariant)[1];
  reportCampaign(invariant.kind.Invariant);

  const templates = test(['--match-contract', '^Vault(Deposit|Invariant)TemplateTest$'], 0);
  assert.equal(templates.length, 7);
  assert.ok(templates.every(([, row]) => row.status === 'Success'));
  const templateCampaign = templates.find(([name]) => name === 'invariant_VaultIsSolventAndAssetsAreConserved()')[1].kind.Invariant;
  assert.equal(templateCampaign.runs, 32);
  assert.equal(templateCampaign.calls, 32 * 32);
  for (const action of ['deposit', 'withdraw']) {
    assert.ok(templateCampaign.metrics['Handler.t.sol:VaultTemplateHandler.' + action].calls > 0);
  }
  console.log('Both skill templates passed all %d tests.', templates.length);

  change('SimpleSavings.sol', 'emit Withdrawn(msg.sender, amount);', 'emit Withdrawn(msg.sender, 0);', () => {
    const weak = test(['--match-contract', '^WeakBaseline$'], 0);
    assert.deepEqual(weak.map(([name]) => name).sort(), weakTests);
    assert.ok(weak.every(([, row]) => row.status === 'Success'));
    console.log('Changed event: both weak tests still pass.');
    expectFailure(eventTest, /log mismatch at param 1:.*got=0x0+\b/i);
  });
  change('SimpleSavings.sol', 'revert WithdrawalLimit(amount,', 'revert WithdrawalLimit(0,', () => {
    expectFailure('test_Withdraw_WhenAmountExceedsCap_RevertsWithExactArguments',
      /WithdrawalLimit\(0,.* != WithdrawalLimit\(2000000000000000001\b/);
  });
  change('SimpleSavings.sol', 'totalSavings -= amount;', 'totalSavings -= amount - 1;', () => {
    expectFailure(eventTest, /total claim delta: 2 != 1/);
  });
  change('Handler.t.sol', 'if (amount > available)', 'if (amount >= available)', () => {
    expectFailure('test_Handler_WhenSeeded_ExecutesBothDirections',
      /InsufficientClaim\(.*, 1000000000000000000\b.*, 1000000000000000000\b/);
  });
  change('HardenedSuite.t.sol', 'address actor = _actor(seed, true);', 'address actor = address(0);', () => {
    // The accounting invariant still passes if every generated withdrawal skips.
    writeFileSync(join(work, 'handler-metrics.jsonl'), '');
    const [[name, row]] = test(['--match-contract', '^SavingsInvariantSuite$', '--match-test', '^invariant_'], 0, true);
    assert.equal(name, savingsInvariant);
    assert.equal(row.status, 'Success');
    assert.ok(row.kind.Invariant.metrics['HardenedSuite.t.sol:SavingsHandler.withdraw'].calls > 0);
    assert.throws(() => reportCampaign(row.kind.Invariant), /withdraw never succeeded/);
    console.log('Campaign checks detected zero successful withdrawals despite passing accounting.');
  });

  const restored = test([], 0);
  assert.deepEqual(restored.map(([name]) => name).sort(), [...original, ...templates].map(([name]) => name).sort());
  assert.ok(restored.every(([, row]) => row.status === 'Success'));
  console.log('Restored all fixtures. %d tests passed.', restored.length);
} finally {
  rmSync(work, { recursive: true, force: true });
}
