// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

/// @notice One-time escrow for a configured exact-transfer asset. Settlement includes any surplus.
contract Escrow is ReentrancyGuard {
    using SafeERC20 for IERC20;

    error InvalidTerms();
    error Unauthorized();
    error InvalidState();
    error InexactTransfer();

    event Funded(uint256 amount);
    event Settled(address indexed recipient, uint256 amount);

    IERC20 public immutable token;
    address public immutable payer;
    address public immutable beneficiary;
    uint256 public immutable amount;
    enum State { Empty, Funded, Settled }
    State public state;

    constructor(IERC20 token_, address beneficiary_, uint256 amount_) {
        if (address(token_).code.length == 0 || beneficiary_ == address(0) || beneficiary_ == msg.sender || amount_ == 0) {
            revert InvalidTerms();
        }
        (token, payer, beneficiary, amount) = (token_, msg.sender, beneficiary_, amount_);
    }

    function fund() external nonReentrant {
        if (msg.sender != payer) revert Unauthorized();
        if (state != State.Empty) revert InvalidState();
        uint256 before_ = token.balanceOf(address(this));
        token.safeTransferFrom(payer, address(this), amount);
        if (token.balanceOf(address(this)) != before_ + amount) revert InexactTransfer();
        state = State.Funded;
        emit Funded(amount);
    }

    function settle(bool release) external nonReentrant {
        (address actor, address recipient) = release ? (payer, beneficiary) : (beneficiary, payer);
        if (msg.sender != actor) revert Unauthorized();
        if (state != State.Funded) revert InvalidState();
        uint256 payout = token.balanceOf(address(this));
        if (payout < amount) revert InexactTransfer();
        uint256 before_ = token.balanceOf(recipient);
        state = State.Settled;
        token.safeTransfer(recipient, payout);
        if (token.balanceOf(address(this)) != 0 || token.balanceOf(recipient) != before_ + payout) revert InexactTransfer();
        emit Settled(recipient, payout);
    }
}
