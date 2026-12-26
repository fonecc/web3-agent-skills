// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC1271} from "@openzeppelin/contracts/interfaces/IERC1271.sol";
import {SignatureChecker} from "@openzeppelin/contracts/utils/cryptography/SignatureChecker.sol";

/// @dev This local wallet accepts one preapproved digest until the test revokes it.
contract WalletPolicyChecks is IERC1271 {
    bytes32 private constant ACTION = keccak256("local action");
    bool private approved;

    function isValidSignature(bytes32 digest, bytes calldata) external view returns (bytes4) {
        if (approved && digest == ACTION) return IERC1271.isValidSignature.selector;
        return 0xffffffff;
    }

    function test_PreapprovalFollowsCurrentWalletPolicy() public {
        approved = true;
        require(SignatureChecker.isValidSignatureNow(address(this), ACTION, ""), "approved");
        require(!SignatureChecker.isValidSignatureNow(address(this), bytes32(0), ""), "other action");
        approved = false;
        require(!SignatureChecker.isValidSignatureNow(address(this), ACTION, ""), "revoked");
    }
}
