// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {IERC20Permit} from "@openzeppelin/contracts/token/ERC20/extensions/IERC20Permit.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";
import {ReentrancyGuardTransient} from "@openzeppelin/contracts/utils/ReentrancyGuardTransient.sol";

interface IMiniVaultOracle {
    /// @return rate Output base units per input base unit, scaled by 1e18.
    /// @return updatedAt Timestamp of the observation.
    function rateAndTimestamp() external view returns (uint256 rate, uint256 updatedAt);
}

/// @notice Local review fixture for curated exact-transfer assets and an independent price source.
contract MiniVaultSwap is ReentrancyGuardTransient {
    using SafeERC20 for IERC20;

    error InvalidConfiguration();
    error Expired(uint256 deadline);
    error MissingAllowance(uint256 available, uint256 required);
    error InexactTransfer(uint256 expected);
    error InvalidQuote();
    error InsufficientCredit(uint256 available, uint256 requested);
    error MinimumOutput(uint256 actual, uint256 minimum);
    error ZeroAmount();

    event Deposited(address indexed account, uint256 amount);
    event Swapped(address indexed account, uint256 amountIn, uint256 amountOut);
    event Withdrawn(address indexed account, uint256 amount);

    IERC20 public immutable inputToken;
    IERC20 public immutable outputToken;
    IMiniVaultOracle public immutable oracle;
    uint256 public immutable maxQuoteAge;
    mapping(address account => uint256) public credit;

    constructor(IERC20 input_, IERC20 output_, IMiniVaultOracle oracle_, uint256 quoteAge_) {
        if (address(input_) == address(output_) || quoteAge_ == 0) revert InvalidConfiguration();
        if (address(input_).code.length == 0 || address(output_).code.length == 0 || address(oracle_).code.length == 0) {
            revert InvalidConfiguration();
        }
        inputToken = input_;
        outputToken = output_;
        oracle = oracle_;
        maxQuoteAge = quoteAge_;
    }

    function deposit(uint256 amount) external nonReentrant {
        _deposit(amount);
    }

    function depositWithPermit(uint256 amount, uint256 deadline, uint8 v, bytes32 r, bytes32 s)
        external
        nonReentrant
    {
        if (amount == 0) revert ZeroAmount();
        if (block.timestamp > deadline) revert Expired(deadline);
        try IERC20Permit(address(inputToken)).permit(msg.sender, address(this), amount, deadline, v, r, s) {}
        catch {
            uint256 available = inputToken.allowance(msg.sender, address(this));
            if (available < amount) revert MissingAllowance(available, amount);
        }
        _deposit(amount);
    }

    function withdraw(uint256 amount) external nonReentrant {
        _debit(amount);
        _payExact(inputToken, amount);
        emit Withdrawn(msg.sender, amount);
    }

    function swap(uint256 amountIn, uint256 minimumOut, uint256 deadline) external nonReentrant {
        if (block.timestamp > deadline) revert Expired(deadline);
        (uint256 rate, uint256 updatedAt) = oracle.rateAndTimestamp();
        if (rate == 0 || updatedAt == 0 || updatedAt > block.timestamp || block.timestamp - updatedAt > maxQuoteAge) {
            revert InvalidQuote();
        }
        uint256 amountOut = Math.mulDiv(amountIn, rate, 1e18);
        if (amountOut == 0 || minimumOut == 0 || amountOut < minimumOut) revert MinimumOutput(amountOut, minimumOut);

        _debit(amountIn);
        _payExact(outputToken, amountOut);
        emit Swapped(msg.sender, amountIn, amountOut);
    }

    function _deposit(uint256 amount) private {
        if (amount == 0) revert ZeroAmount();
        uint256 before_ = inputToken.balanceOf(address(this));
        inputToken.safeTransferFrom(msg.sender, address(this), amount);
        uint256 after_ = inputToken.balanceOf(address(this));
        if (after_ < before_ || after_ - before_ != amount) revert InexactTransfer(amount);
        credit[msg.sender] += amount;
        emit Deposited(msg.sender, amount);
    }

    function _debit(uint256 amount) private {
        if (amount == 0) revert ZeroAmount();
        uint256 available = credit[msg.sender];
        if (amount > available) revert InsufficientCredit(available, amount);
        credit[msg.sender] = available - amount;
    }

    function _payExact(IERC20 token, uint256 amount) private {
        uint256 held = token.balanceOf(address(this));
        uint256 received = token.balanceOf(msg.sender);
        token.safeTransfer(msg.sender, amount);
        uint256 remaining = token.balanceOf(address(this));
        uint256 finalBalance = token.balanceOf(msg.sender);
        if (remaining > held || held - remaining != amount || finalBalance < received || finalBalance - received != amount) {
            revert InexactTransfer(amount);
        }
    }
}
