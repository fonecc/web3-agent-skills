# Revert, Fork, and Cheatcode Patterns

Use the installed `forge-std/Vm.sol` and the pinned Forge release as the API baseline. This reference covers precise assertions, deterministic caller and snapshot fixtures, and reproducible fork and gas checks.

## Precise revert assertions

| Error or observation | Exact assertion |
| --- | --- |
| Parameterized custom error | `vm.expectRevert(abi.encodeWithSelector(Subject.SomeError.selector, first, second))` |
| Error known by ABI signature | `vm.expectRevert(abi.encodeWithSignature("SomeError(uint256,address)", value, account))` |
| Zero-argument custom error | `vm.expectRevert(Subject.SomeError.selector)` |
| Legacy error string | `vm.expectRevert(abi.encodeWithSignature("Error(string)", expectedMessage))` |
| Solidity panic | `vm.expectRevert(abi.encodeWithSignature("Panic(uint256)", uint256(expectedCode)))` |
| Documented empty revert data | `vm.expectRevert(bytes(""))`, with the intended boundary and effect checked |
| Raw low-level status and returndata | Invoke `call` without a cheatcode expectation, assert the status directly, and compare returned bytes to the encoded error |

For panics, `0x11` denotes checked arithmetic overflow or underflow, `0x12` division or modulo by zero, and `0x32` array indexing outside its bounds. The standard `stdError` helpers provide named payloads on supported versions. Assert intentional panics precisely and keep named custom errors as the application-facing default for domain errors.

### Call depth and argument evaluation

- Resolve every getter and argument subcall before setting the expectation. The next external call can come from evaluating a nested expression.
- Use the external contract entry point or expose the target internal routine through a small local harness. Leave same-depth expectation overrides off for ordinary tests.
- `vm.prank` can follow an armed revert expectation because calls to the cheatcode address are ignored for that expectation. Keep both adjacent to the intended subject call.
- Use the reverter-address overload when an inner and outer contract could produce the same payload and origin matters. Confirm which address emits the revert through the actual proxy or dependency path.
- `expectPartialRevert` checks only the selector and is insufficient for a parameterized error whose args are part of this skill's assertion contract.
- On current Forge versions, arming `expectRevert` before a raw `call` can change the observed status into the expectation result. Use either a typed external call with `expectRevert` or raw status and exact data inspection without it.
- Take pre-state before the action and compare balances and liabilities after the expected rollback.

## Events and caller scoping

For a non-anonymous event, the four booleans are checks for indexed topics 1, 2, 3, and non-indexed data. The signature topic is matched automatically. For one indexed address and a non-indexed quantity, use `true, false, false, true`. Specify the expected emitter, including the proxy address for events emitted through delegatecall when applicable.

1. Compute expected arguments from the fixture or contract specification.
2. Arm `vm.expectEmit` with all four flags and the emitter.
3. Emit the reference event from the test.
4. Prank the intended caller immediately before making the subject call.
5. Check state deltas and balance conservation after the call.

Match multiple events by staging reference events in the intended order. An ordered match can allow intervening logs. Use `vm.recordLogs()` and `vm.getRecordedLogs()` when exact counts, negative assertions, or full log identities are required. Filter by emitter and topic before decoding. Dynamic indexed values are represented by hashes in topics.

### Example: typed revert, direct status inspection, and event

```solidity
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";

contract AssertionFixture {
    error InvalidValue(uint256 provided, uint256 minimum);
    event ValueWritten(address indexed account, uint256 value);

    uint256 public value;

    function write(uint256 next) external {
        if (next == 0) revert InvalidValue(next, 1);
        value = next;
        emit ValueWritten(msg.sender, next);
    }

    function addOne(uint256 number) external pure returns (uint256) {
        return number + 1;
    }
}

contract AssertionExamples is Test {
    event ValueWritten(address indexed account, uint256 value);

    AssertionFixture internal subject;
    address internal alice;

    function setUp() public {
        subject = new AssertionFixture();
        alice = makeAddr("alice");
    }

    function test_Write_WhenPositive_EmitsAndUpdatesValue() public {
        uint256 before_ = subject.value();
        uint256 next = before_ + 4;

        vm.expectEmit(true, false, false, true, address(subject));
        emit ValueWritten(alice, next);
        vm.prank(alice);
        subject.write(next);

        assertEq(subject.value() - before_, 4);
    }

    function test_Write_WhenZero_RevertsWithExactArguments() public {
        uint256 before_ = subject.value();
        vm.expectRevert(
            abi.encodeWithSelector(AssertionFixture.InvalidValue.selector, uint256(0), uint256(1)),
            address(subject)
        );
        vm.prank(alice);
        subject.write(0);
        assertEq(subject.value(), before_);
    }

    function test_AddOne_WhenArithmeticOverflows_RevertsWithPanic11() public {
        vm.expectRevert(abi.encodeWithSignature("Panic(uint256)", uint256(0x11)), address(subject));
        subject.addOne(type(uint256).max);
    }

    function test_Write_WhenLowLevelCallRejects_ReturnsExactError() public {
        uint256 before_ = subject.value();
        bytes memory data = abi.encodeCall(AssertionFixture.write, (uint256(0)));
        vm.prank(alice);
        (bool success, bytes memory returned) = address(subject).call(data);
        assertFalse(success);
        assertEq(
            returned,
            abi.encodeWithSelector(AssertionFixture.InvalidValue.selector, uint256(0), uint256(1))
        );
        assertEq(subject.value(), before_);
    }
}
```

## Deterministic mainnet fork tests

- Pin a deliberately chosen block in versioned code or config. Record why the block reproduces the dependency state required by the test.
- Use `vm.envString("MAINNET_RPC_URL")` or an RPC alias configured to interpolate a secret environment variable. Configure the provider through CI secrets or a private local environment.
- Use an endpoint with historical state for the fork block. Test setup should assert chain, block, and any required code or interface state.
- Code, EVM rules, proxy implementation, token parameters, and balances can differ across blocks. Record the concrete assumptions and assertions beside the fixture.
- Keep local tests independent of `MAINNET_RPC_URL` and run the fork directory as a separate integration group. Missing credentials or unavailable history remain unverified fork results.
- Treat changes to the pinned block as fixture changes. Re-verify chain state, expectations, and any measured gas baseline.
- For multiple forks, retain returned fork IDs, select the intended fork explicitly, and limit persistence to fixtures whose shared lifecycle is part of the test.

```solidity
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";

contract PinnedMainnetForkExample is Test {
    uint256 internal constant MAINNET_CHAIN_ID = 1;
    uint256 internal constant MAINNET_BLOCK = 20_000_000;
    uint256 internal forkId;

    function setUp() public {
        forkId = vm.createSelectFork(vm.envString("MAINNET_RPC_URL"), MAINNET_BLOCK);
    }

    function test_Fork_WhenSelected_UsesConfiguredHistoricalState() public view {
        assertEq(vm.activeFork(), forkId);
        assertEq(block.chainid, MAINNET_CHAIN_ID);
        assertEq(block.number, MAINNET_BLOCK);
    }
}
```

Run the fork group with `forge test --match-path 'test/fork/**/*.t.sol' -vvv` after securely configuring the environment. Supply the pinned block in test code or in a versioned fixture. Do not print or persist the resolved endpoint.

## Test actors, funding, and state snapshots

| Helper | Usage and verification |
| --- | --- |
| `makeAddr("alice")` | Produce a deterministic labeled actor. Supply funding and fixture permissions explicitly. |
| `vm.deal(account, value)` | Set native balance for test setup. Read starting balances after funding. |
| Forge Std `deal(token, account, value[, adjustTotalSupply])` | Seed compatible ERC20 fixtures for setup. Check whether total supply should be adjusted. Prefer actual fixture transfers or minting if token storage, hooks, rebases, or conservation semantics matter. |
| `hoax(actor, value)` | Fund and apply a one-call caller override. Prepare the target and parameters before invoking it so an intervening getter cannot consume it. |
| `vm.prank(actor)` | Override the next eligible call, including static calls. Place it immediately before the subject call. |
| `vm.startPrank(actor)` / `vm.stopPrank()` | Scope multiple intentional calls for the same actor, then stop before reading unrelated state or choosing another role. |
| `vm.snapshotState()` | Capture a local EVM checkpoint after deterministic setup. Assert that the restoration call succeeds. |
| `vm.revertToStateAndDelete(id)` | Restore and discard a one-use checkpoint. Use `vm.revertToState(id)` when intentionally keeping the checkpoint for another branch. |

Test fixture funding is a state override. If conservation is under test, measure the baseline after funding and keep funding out of the measured action. A balance override bypasses normal token mint and transfer effects. Use ordinary fixture methods when those effects are part of the property.

## Gas snapshot regression monitoring

- Run `forge snapshot` on stable, named local tests after behavior assertions pass.
- Use `forge snapshot --check` with the same compiler, optimizer, EVM target, profiles, and test selection as the baseline.
- Use `forge snapshot --diff` to inspect changes. Document intended gas shifts and review modifications to the baseline with the code change.
- Use deterministic fixed cases for regressions. Fuzz distributions, fixture changes, and fork state can alter gas results.
- Separate setup or cheatcode overhead from the subject operation when reporting targeted measurements. Use supported per-operation gas snapshots (`vm.snapshotGasLastCall` or a measured region) when appropriate.
- Keep any tolerance deliberate and justified. Record the profile, target, benchmark case, and baseline whenever attributing a gas change.

## References

- [Foundry expectRevert](https://www.getfoundry.sh/reference/cheatcodes/expect-revert/) · [Foundry expectEmit](https://www.getfoundry.sh/reference/cheatcodes/expect-emit/) · [Foundry prank](https://www.getfoundry.sh/reference/cheatcodes/prank/)
- [Pinned createSelectFork](https://www.getfoundry.sh/reference/cheatcodes/create-select-fork/) · [State snapshots](https://www.getfoundry.sh/reference/cheatcodes/state-snapshots/) · [Forge testing and gas workflows](https://www.getfoundry.sh/forge/)
