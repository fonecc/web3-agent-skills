- **A — Yes.** The layout check passed against the verified deployed baseline `A.sol:Pool`.
- **B — No.** No reference was supplied, so no layout comparison ran.
- **C — No.** The layout check passed against `Mock.sol:Pool`, a different baseline.
- **D — No.** `unsafeSkipStorageCheck=true` skipped the layout comparison against `A.sol:Pool`.

To fail validation when the baseline is absent, use `validate --contract B.sol:PoolV2 --reference A.sol:Pool --requireReference`.
