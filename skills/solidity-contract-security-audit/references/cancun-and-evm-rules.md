# Cancun and EVM Rules

Open this reference for deployment compatibility, transient state, contract lifecycle, or low-level arithmetic and memory code.

## Compiler target and chain behavior

| Control | Review decision |
| --- | --- |
| Version | Recover the exact compiler from build info or the build command. Intersect all source and imported version ranges for each artifact. |
| Compilation | Pin `evmVersion` in each artifact-producing build profile. Solidity 0.8.24 exposes `TLOAD`, `TSTORE`, and `MCOPY` in assembly when targeting Cancun. |
| Deployment | Compare the target configuration with the fork features documented by each deployment chain, including L2s. Use the intended block or release horizon and record the evidence source. |
| Execution | Inspect reachable code in creation and runtime artifacts, including linked and factory-created code. A chain's fork rules determine execution semantics even for bytecode compiled with an older target. |

When shipping one artifact, target the common supported instruction set and use compatible implementations throughout. For separate artifacts, pin the profile and compiler per target and test each selected binary in a matching local environment.

- **Existing 0.8.x build.** Keep compatible pins. Check feature availability on the pinned compiler. The Cancun example below targets the 0.8 line.
- **0.9.x build or migration.** Review [breaking changes](https://docs.soliditylang.org/en/v0.9.0/090-breaking-changes.html), including the removal of ABI coder v1. Rebuild with the intended profile and compare ABI, errors, storage and test outcomes to the previous build.
- **Conflict or missing evidence.** For example, a source pinned to 0.9.0 cannot import a library requiring `^0.8.20`. Name both files and constraints. Keep the gap open until compatible sources compile together. Avoid widening third-party pragmas or silently changing the project compiler.
- **Compiler advisories.** Match the [official compiler records](https://docs.soliditylang.org/en/latest/bugs.html) to the actual release, optimizer, IR, EVM target and relevant language features. A version match alone warrants a compatibility check. Report which conditions were verified and which remain unknown.

### Shanghai `PUSH0` and L2s

`PUSH0` is a Shanghai opcode under EIP-3855. A Solidity build can contain it even if the application source never names it. For a target without verified Shanghai opcode support, select a compatible pre-Shanghai target such as `paris` where supported and use dependencies that compile for that target. For a target supporting Shanghai but lacking Cancun opcodes, a Shanghai build can use `PUSH0` while avoiding Cancun-specific instructions. Confirm support chain by chain rather than inferring it from Ethereum mainnet or an L2 family name. Inspect disassembly and smoke-test both deployment and the relevant runtime entry points.

## EIP-1153 transient storage

- `TSTORE` and `TLOAD` access a separate transient keyspace. The executing storage owner keeps these values across its call frames within one transaction.
- The transaction starts with empty transient state, and the state is cleared at transaction end. Frame reverts roll back transient writes made in the reverted frame and its descendants.
- Under `CALL` the callee has its own transient storage. Under `DELEGATECALL` the caller's storage context owns the transient state, which lets proxy modules share a lock and requires coordinated slots.
- A static frame can read transient storage with `TLOAD`. A `TSTORE` in that frame causes an exception.
- Use transient storage for bounded transaction-local state, such as a shared guard or a pending callback context. Keep balances, nonces, and authorization that must survive transactions in persistent storage.
- Prefer OZ v5.1+ `ReentrancyGuardTransient` on verified EIP-1153 targets. Verify the exact installed variant and its compiler floor. Use a compatible persistent guard on other targets.
- Acquire the lock before calling outside the contract. Clear it on each successful completion so sequential operations in a batch stay usable. Review assembly `return` paths that can bypass modifier cleanup.
- Guard all entry points crossing the same invariant. Make guarded external functions call unguarded internal helpers when they need shared logic.
- Separate transient slot identifiers by purpose and delegated storage context. A permanent storage slot and a transient slot with the same number occupy distinct keyspaces.

**Record.** The storage owner, slot purpose, acquisition and cleanup points, static-call constraints, and expected behavior for multiple valid calls in one transaction.

## EIP-6780 `SELFDESTRUCT` and factories

- Under Cancun, executing `SELFDESTRUCT` outside the affected account's creation transaction halts the frame and transfers its ETH to the beneficiary, while its code, storage, and account remain. When the beneficiary is the same account in this case there is no balance change.
- The legacy deletion behavior applies if that account was created in the same transaction. A newly created implementation called by an older proxy through `DELEGATECALL` does not make the proxy newly created.
- Review factory registries, deterministic addresses, upgrade scripts, and shutdown code that assume an existing contract disappears or can later be redeployed at the same address.
- Use an explicit decommissioned state, controlled withdrawal, and a new deployment or a supported upgrade migration. Preserve outstanding liabilities when sweeping surplus ETH.
- Treat balance changes as possible without executing a receiver hook. Use ledger accounting for liabilities and classify actual excess balance separately.
- Model the behavior at the target fork in a local lifecycle check. Record which addresses and account state must persist and the expected recovery path.

## EIP-5656 `MCOPY` and memory safety

`MCOPY` copies exactly the supplied byte count and supports overlapping memory ranges. Its arguments are destination, source, and byte length. It does not allocate Solidity objects or validate buffer bounds. Use high-level copying as the default. With assembly, prove the source and destination belong to valid memory regions and account for length-dependent memory expansion.

The following helper copies only the initialized payload from one Solidity allocation into another. Compile it with `evmVersion` set to `cancun` on an EIP-5656 target.

```solidity
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

library CancunMemory {
    function copy(bytes memory source) internal pure returns (bytes memory result) {
        uint256 length = source.length;
        result = new bytes(length);
        assembly ("memory-safe") {
            mcopy(add(result, 0x20), add(source, 0x20), length)
        }
    }
}
```

### Assembly and arithmetic checklist

- [ ] Use `assembly ("memory-safe")` only when every path respects Solidity's memory model. The annotation is a compiler promise.
- [ ] Limit ordinary scratch writes to `0x00–0x3f`, preserve the free-memory pointer at `0x40` and the zero slot at `0x60`, and allocate retained data correctly.
- [ ] Use valid bounds for calldata, memory, and return data. For unbounded return data, allocate from the free-memory pointer subject to the relevant bounds instead of copying into fixed scratch space.
- [ ] For memory arrays, preserve the length header and the allocation boundary. Verify pointer arithmetic and test zero, word-boundary, and non-word-aligned lengths.
- [ ] Normalize upper bits before relying on narrow values in assembly. Prove safe truncation or use a checked cast before a downcast in Solidity.
- [ ] Leave Solidity arithmetic checked by default. For each `unchecked` operation record the preceding bounds, why callbacks cannot invalidate them, and the input edges that exercise the proof.
- [ ] Remember that narrowing casts can discard bits even outside `unchecked`, and division by zero still reverts within `unchecked`.
- [ ] Check multiplication before division and choose explicit rounding. Use full-precision math when the intermediate product can overflow despite a valid final quotient.
- [ ] Compile and check the production optimizer and IR settings. Record the invariant checked for any assembly used on a material path.

## Sources

- EVM instruction and execution semantics. [EIP-1153](https://eips.ethereum.org/EIPS/eip-1153) · [EIP-6780](https://eips.ethereum.org/EIPS/eip-6780) · [EIP-5656](https://eips.ethereum.org/EIPS/eip-5656) · [EIP-3855](https://eips.ethereum.org/EIPS/eip-3855)
- Solidity 0.8.24 compiler options and memory model. [Compiler targets](https://docs.soliditylang.org/en/v0.8.24/using-the-compiler.html) · [Inline assembly](https://docs.soliditylang.org/en/v0.8.24/assembly.html)
- Library guard availability and usage. [OpenZeppelin guard APIs](https://docs.openzeppelin.com/contracts/5.x/api/utils)
- Local source reviewed for this guide. 0xF1 Solidity Guide lessons 15, 17, and 18 and their Foundry companion implementations.
