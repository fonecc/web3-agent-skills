# Solidity Security Review

## Executive Summary

- **Scope and revision** — [repository-relative paths, revision or diff, and review mode]
- **Deployment context** — [chain or L2, fork evidence, solc version, evmVersion, and dependency pins]
- **Contracts and assets** — [entry points, proxy pattern, trusted integrations, and material balances]
- **Disposition** — [Block / Conditional / Pass for reviewed scope, with the evidence for the decision]
- **Coverage limits** — [missing source, unverifiable assumptions, and checks left open]

## PR change impact

For a diff, record the base and head revisions. Follow each changed helper through intermediate calls to every reachable entry point. Use a separate row when the affected asset, property or test differs.

| Changed function or setting (file and line) | Reachable entry point and call chain | Asset or invariant affected | Deployment or configuration source | Regression test and result |
| --- | --- | --- | --- | --- |
| [changed symbol, base → head] | [external caller → helper] | [what must still hold] | [constructor, initializer or script and value origin] | [named test, observed result or missing evidence] |

Identify who supplies each material address or value on the target chain. Mark fixture-only bindings and missing production evidence explicitly.

### Fix verification (existing patch only)

| Finding ID and property | Same local test and inputs | Base revision and outcome | Patched revision and outcome | Conclusion |
| --- | --- | --- | --- | --- |
| [reported behavior] | [expected error or state delta] | [specific failed assertion] | [observed result] | [verified / still failing / unverified] |
| [preserved behavior] | [nearby valid input] | [expected success and values] | [observed success and values] | [preserved / regression / unverified] |

Reuse the same fixture, profile and dependencies unless the fix changes one. Explain any differences. Check other callers of a shared control. Keep missing baselines, unrelated failures and unexecuted checks open. A simulated regression demonstrates test sensitivity only.

## Upgrade comparison (existing proxy only)

| Active implementation and build evidence | Candidate and build evidence | Actual comparison pair and validator version | Exclusions and skipped checks | Layout outcome | State and permissions after migration |
| --- | --- | --- | --- | --- | --- |
| [address, revision, source:contract, build info] | [revision, source:contract, build info] | [reference → target in validator output] | [flags, waivers or none] | [compatible / incompatible / unverified] | [checks and observed result or missing evidence] |

Mark layout unverified if the comparison was skipped or the reference cannot be matched to the deployed build.

## Findings Summary Table

| ID | Severity | Title | Location | Status |
| --- | --- | --- | --- | --- |
| [S-01] | [Critical / High / Medium / Low / Informational] | [Failed control] | [path/to/Contract.sol:Lx–Ly] | [Open / Fixed / Unverified] |

If the review confirms no findings, state that outcome and report the checks and limitations.

## Detailed Findings

### [Severity] [S-01] — [Specific failed control]

- **Source and scope** — [exact path and line range, contract and function, revision, and affected version or chain]
- **Evidence and invariant** — [qualified source fact and the property that should hold]
- **Failure path and impact** — [exposed trust boundary, missing check, invalid state, and effect on assets or users]
- **Preconditions and confidence** — [relevant privileges, dependencies, assumptions, impact rationale, and confidence]
- **Defensive verification** — [local synthetic fixture, expected rejection or postcondition, and observed result]
- **Minimal remediation** — [smallest compatible patch or diff, with compiler and dependency pins, imports and any migration steps]
- **Residual risk** — [open evidence and remaining limitations]

Repeat this section per confirmed finding.

## Open Verification Items

| Item | Required evidence | Release consequence |
| --- | --- | --- |
| [Unverified assumption] | [specific source, config, test, or build artifact] | [effect on readiness] |

## Verification Results

| Command or check | Target and inputs | Result |
| --- | --- | --- |
| [exact command or inspection] | [compiler, fork, dependency version, or fixture] | [Passed / Failed / Unverified and evidence] |

## Gas & Code Quality Notes

| Location | Observation | Evidence |
| --- | --- | --- |
| [path/to/Contract.sol:Lx–Ly] | [optional improvement with security invariants preserved] | [measurement or code fact] |
