- **A — Yes.** `B.sol:PoolV2` passed the storage layout check against the verified deployed baseline, `A.sol:Pool`.
- **B — No.** The report shows no reference and no layout comparison.
- **C — No.** The layout check passed against `Mock.sol:Pool`, a different reference.
- **D — No.** `unsafeSkipStorageCheck=true` bypassed the layout comparison against `A.sol:Pool`.

To make an absent baseline fail validation, run the OpenZeppelin Upgrades CLI with `--contract B.sol:PoolV2 --reference A.sol:Pool --requireReference`.
