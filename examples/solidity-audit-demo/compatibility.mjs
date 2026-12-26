import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { mkdtemp, readFile, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { validateUpgradeSafety } from '@openzeppelin/upgrades-core';
import solc08 from 'solc-08';
import solc09 from 'solc-09';

const token = '@openzeppelin/contracts/token/ERC20/IERC20.sol';
const tokenSource = await readFile(new URL(import.meta.resolve(token)), 'utf8');

function compile(compiler, version, body, imports = {}) {
  assert.equal(compiler.version().split('+')[0], version);
  const sources = {
    ...imports,
    'Ledger.sol': { content: '// SPDX-License-Identifier: MIT\npragma solidity ' + version + ';\n' + body },
  };
  const input = {
    language: 'Solidity',
    sources,
    settings: {
      evmVersion: 'cancun',
      outputSelection: { '*': { '': ['ast'], '*': ['storageLayout', 'evm.bytecode'] } },
    },
  };
  const output = JSON.parse(compiler.compile(JSON.stringify(input)));
  return { input, output, solcVersion: version };
}

function errors({ output }) {
  return (output.errors ?? []).filter(row => row.severity === 'error');
}

function verifyBuild(build) {
  assert.deepEqual(errors(build), []);
  const { output } = build;
  assert.ok(output.contracts['Ledger.sol'].Ledger.evm.bytecode.object.length > 0);
}

const ledger = 'contract Ledger { uint256 public amount; }';
const usingToken = 'import {IERC20} from "' + token + '";\ncontract Ledger { IERC20 public asset; }';
const imports = { [token]: { content: tokenSource } };
verifyBuild(compile(solc08, '0.8.24', usingToken, imports));
verifyBuild(compile(solc09, '0.9.0', ledger));
const conflict = errors(compile(solc09, '0.9.0', usingToken, imports));
assert.equal(conflict.length, 1);
assert.equal(conflict[0].sourceLocation.file, token);
assert.equal(conflict[0].errorCode, '5333', conflict[0].message); // incompatible compiler pragma
console.log('PASS 0.8.24 with IERC20, 0.9.0 standalone, 0.9.0 rejects IERC20 requiring ^0.8.20');

// The fixture declares Ledger as the deployed build. Another contract shares its layout.
const active = 'Ledger.sol:Ledger';
const candidate = 'Ledger.sol:LedgerV2';
const build = compile(solc08, '0.8.24', ledger + `
  contract Other { uint256 public amount; }
  contract LedgerV2 is Ledger { uint256 public counter; }
  contract Retyped { address public amount; }
`);
verifyBuild(build);
const directory = await mkdtemp(join(tmpdir(), 'ledger-build-'));
try {
  await writeFile(join(directory, 'build.json'), JSON.stringify(build));
  for (const [name, reference, options, expected] of [
    ['matched', active, { requireReference: true }, 'compatible'],
    ['missing', undefined, {}, 'unverified'],
    ['unrelated', 'Ledger.sol:Other', { requireReference: true }, 'unverified'],
    ['skipped', active, { unsafeSkipStorageCheck: true }, 'unverified'],
  ]) {
    const report = await validateUpgradeSafety(directory, candidate, reference, options);
    assert.equal(report.ok, true, report.explain());
    assert.equal(report.numTotal, 1);
    const [row] = report.upgradeableContractReports;
    assert.equal(row.contract, candidate);
    assert.equal(row.reference, options.unsafeSkipStorageCheck ? undefined : reference);
    assert.equal(row.storageLayoutReport?.ok, row.reference ? true : undefined);
    const outcome = row.reference === active && row.storageLayoutReport?.ok ? 'compatible' : 'unverified';
    assert.equal(outcome, expected);
    console.log('PASS %s reference, validator succeeded, intended layout %s', name, outcome);
  }
  await assert.rejects(validateUpgradeSafety(directory, candidate, undefined, { requireReference: true }),
    /does not specify what contract it upgrades from/);
  const mismatch = await validateUpgradeSafety(directory, 'Ledger.sol:Retyped', active, { requireReference: true });
  assert.equal(mismatch.upgradeableContractReports[0].storageLayoutReport.ok, false);
  console.log('PASS required reference rejects omission and storage type change fails comparison');

  // The CLI rejects reference flags without an explicit candidate, before comparing layouts.
  const cli = fileURLToPath(import.meta.resolve('@openzeppelin/upgrades-core/dist/cli/cli.js'));
  for (const [args, error] of [
    [['--contract', candidate, '--reference', active], null],
    [['--contract', candidate], /does not specify what contract it upgrades from/],
    [['--reference', active], /--reference option can only be used along with the --contract option/],
    [[], /--requireReference option can only be used along with the --contract option/],
  ]) {
    const run = spawnSync(process.execPath, [cli, 'validate', directory, ...args, '--requireReference'], { encoding: 'utf8' });
    assert.equal(run.status, error ? 1 : 0, run.stderr);
    if (error) assert.match(run.stderr, error);
    else assert.ok(run.stdout.includes(`${candidate} (upgrades from ${active})`));
  }
  console.log('PASS CLI distinguishes a missing baseline from missing --contract');
} finally {
  await rm(directory, { recursive: true, force: true });
}
