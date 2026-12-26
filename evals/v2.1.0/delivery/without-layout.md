Only **run A** establishes storage layout compatibility with the deployed build.

- **A — Yes.** The layout check passed against the verified baseline, `A.sol:Pool`.
- **B — No.** The reference was absent, so no layout comparison ran.
- **C — No.** The layout check passed against `Mock.sol:Pool`, a different build.
- **D — No.** `unsafeSkipStorageCheck=true` skipped the comparison with `A.sol:Pool`.

To make a missing baseline fail validation, run OpenZeppelin’s `validate` command with `--reference A.sol:Pool --requireReference`.
