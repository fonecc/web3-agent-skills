# Raw Solidity versus OpenZeppelin v5

Open this reference when choosing a primitive, porting from OZ v4, reviewing an inheritance override, or changing proxy storage.

## Engineering decision matrix

| Decision | Use raw code for | Require in a new production design |
| --- | --- | --- |
| Transfer and accounting | Protocol-specific units, receipt measurements, and token eligibility rules | OZ `SafeERC20` for external ERC20 calls and a separate rule for the amount credited or paid |
| Token implementation | Business rules at a narrowly scoped extension point | OZ `ERC20` and applicable extensions. Preserve transfer, mint, and burn semantics through `super._update` |
| Typed signatures | Encoding the application's action, requested amount, recipient, and deadline | OZ `ERC20Permit` for standard issuance, or vetted `EIP712`, `ECDSA`, and where required `SignatureChecker` for the actual signed action |
| Guard | Selecting protected entry points and proving the guarded invariant | OZ `ReentrancyGuardTransient` on verified EIP-1153 targets, otherwise a storage-backed guard appropriate to the deployment pattern |
| Proxy | Application initialization, business storage, and migration logic | OZ proxy and upgrade components, implementation lock, atomic initialization, and validated layout |
| Authority | Domain-specific rules about which transition is allowed | `Ownable2Step` for a single role holder or `AccessControl` for independently assigned roles |
| Small utilities | Bounded arithmetic, domain errors, and immutable protocol parameters | Checked math by default, checked casts or range proofs, and documented rounding |

A locally named `raw` or `oz` directory is a teaching convention. Follow imports and overrides to verify which primitive performs each security check. Pin the chosen dependency version and use a reviewed version that fits the chain target and compiler floor. New-deployment preferences are subordinate to layout compatibility on live proxies.

## OZ v5 migration checks

- **Token hooks.** In v5 customize ERC20 transfers, minting, and burning via `_update`. Call `super._update` once for the underlying state change and test all three cases. Handle the zero-address mint and burn sentinels intentionally.
- **Ownership.** v5 `Ownable` takes an explicit initial owner. For proxies call the applicable initializer and assign the intended governance address in the same deployment transaction.
- **Paths.** Examples using v4 `security/ReentrancyGuard.sol` or `security/Pausable.sol` need the v5 `utils` import paths. Inspect the storage-based versus transient variant and the initializer contract in the resolved release.
- **Errors.** Many v5 APIs report custom errors. Update tests and integrations that previously decoded revert strings, and keep stable public selectors where clients depend on them.
- **Upgrade APIs.** v5 UUPS exposes `upgradeToAndCall` under the versioned interface. Update authorization and deployment tooling for the exact API. A v5 transparent proxy creates its `ProxyAdmin` with the supplied initial owner, so review the admin address and ownership separately.
- **Major releases.** Treat OZ v4 to v5 storage layouts as incompatible by default for existing proxies. Keep the current compatible major for a narrow security patch, or design and validate a separate migration. Check both application and inherited storage against the deployed baseline.
- **Validation.** A compiler enforces the existence of an abstract override, while reviewers must prove that the effective `_authorizeUpgrade` restricts the correct callers.

## ERC-7201 namespace review

1. Assign one stable, unique identifier per storage module and annotate its struct with `@custom:storage-location erc7201:<id>`. Check uniqueness across inherited and delegated modules.
2. Derive the root with the standard formula `keccak256(abi.encode(uint256(keccak256(bytes(id))) - 1)) & ~bytes32(uint256(0xff))`. Generate and independently verify the corresponding slot constant used by the storage accessor.
3. Distinguish ERC-7201 application or library namespaces from ERC-1967 proxy administration and implementation slots. Validate both where custom assembly writes storage.
4. Compare struct member order, type, packing, and nested layout against the previously deployed version. Append compatible fields, keep the namespace identifier fixed, and validate with compiler storage-layout output and an upgrades validator.
5. Review explicit assembly writes, retained linear slots, and reserved gaps separately. The annotation documents intent and enables tooling. The slot accessor and migration code determine actual storage behavior.
6. Review inheritance changes for layout, method resolution, and initializer order. A layout-compatible inheritance change can still alter behavior.
7. Check that the compiler and validator support namespace validation and that build info includes annotations from each relevant source.

## Upgrade comparison evidence

For an existing proxy, trace its active implementation to the original build info. Identify the proposed build separately. Match each by source path, contract name, revision and build settings. A similarly named contract or a later local rebuild can describe a different layout.

1. Use clean build info with AST and storage layouts for both versions. Keep previous build artifacts separate from regenerated outputs.
2. In [OpenZeppelin Upgrades Core](https://docs.openzeppelin.com/upgrades-plugins/api-core), select the candidate with `--contract` and request `--requireReference`. Specify the old implementation via `--reference` or the candidate's `@custom:oz-upgrades-from`. For a separate previous build, use `--referenceBuildInfoDirs` and its directory prefix. In Foundry Upgrades check the resolved `referenceContract` or annotation.
3. Record the actual comparison pair, tool version, exclusions and waived checks. A required reference proves presence only. Verify its identity against the deployment record. No reference, an unrelated reference or `--unsafeSkipStorageCheck` leaves the intended layout **unverified**, regardless of exit status.
4. Distinguish a failed comparison from a missing comparison. A successful match establishes layout compatibility for that pair only. Verify initialization, permissions and preservation of existing state through the intended upgrade path separately.

## Errors, configuration, and permissions

- Use named custom errors with parameters that identify the violated bound or rejected input. Put the actionable check beside the state transition. Verify code size or gas differences with the actual build if they matter to the decision.
- Give `constant` values a compile-time, documented scope and unit. Use `immutable` for values fixed during construction. For a proxy, an implementation's immutable values are embedded in its code, shared by all proxies using it, and can change when the implementation changes.
- Store per-proxy configuration in initialized proxy storage. Validate it on initialization and each governance-controlled update.
- Use `Ownable2Step` when one owner is accountable and the intended recipient can accept ownership. Verify both nomination and acceptance, plus renunciation behavior for required administrative functions.
- Use `AccessControl` when roles have distinct grant and revocation lifecycles. Specify each role's administrator and give sensitive roles the least necessary privilege. For `DEFAULT_ADMIN_ROLE`, consider `AccessControlDefaultAdminRules` and the required governance delay.
- Assign upgrade, emergency, and operational roles explicitly. Keep the upgrade role separate where the deployment model requires that distinction.
- Test effective authorization through the proxy and role-management paths. Validate changes in ownership and role assignment separately from the ABI.

### Minimal UUPS authorization example

This example targets a new UUPS deployment using matching OZ Contracts and Contracts Upgradeable v5.0.2 packages. Pass encoded `initialize` calldata to the proxy constructor and check ownership through the proxy. Follow the installed APIs for subsequent v5 releases.

```solidity
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Ownable2StepUpgradeable} from
    "@openzeppelin/contracts-upgradeable/access/Ownable2StepUpgradeable.sol";
import {UUPSUpgradeable} from
    "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";

contract GovernedImplementation is Ownable2StepUpgradeable, UUPSUpgradeable {
    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    function initialize(address initialOwner) external initializer {
        __Ownable_init(initialOwner);
        __Ownable2Step_init();
        __UUPSUpgradeable_init();
    }

    function _authorizeUpgrade(address) internal override onlyOwner {}
}
```

Verify that the owner is set through initialization, the implementation rejects direct initialization, and the upgrade route enforces the configured authority. Validate the full storage diff each time the implementation changes.

## Sources

- Library version changes and migration. [OZ v5.0.0 release](https://github.com/OpenZeppelin/openzeppelin-contracts/releases/tag/v5.0.0) · [OZ upgradeable package](https://docs.openzeppelin.com/contracts/5.x/upgradeable) · [Proxy APIs](https://docs.openzeppelin.com/contracts/5.x/api/proxy)
- Storage namespaces and upgrade validation. [ERC-7201](https://eips.ethereum.org/EIPS/eip-7201) · [Writing upgradeable contracts](https://docs.openzeppelin.com/upgrades-plugins/writing-upgradeable)
- Permission model and guard variants. [OZ access control](https://docs.openzeppelin.com/contracts/5.x/access-control) · [OZ utility APIs](https://docs.openzeppelin.com/contracts/5.x/api/utils)
- Local source reviewed for this guide. 0xF1 Solidity Guide lessons 10, 24, 37, and 44–47 and their raw and OZ companion implementations.
