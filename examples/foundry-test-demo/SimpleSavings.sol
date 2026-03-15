// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @notice Native-asset savings fixture with a cap per withdrawal.
contract SimpleSavings {
    error ZeroAmount();
    error WithdrawalLimit(uint256 requested, uint256 limit);
    error InsufficientSavings(uint256 requested, uint256 available);
    error PayoutFailed();

    event Deposited(address indexed account, uint256 amount);
    event Withdrawn(address indexed account, uint256 amount);

    uint256 public constant MAX_WITHDRAWAL = 2 ether;
    uint256 public totalSavings;
    mapping(address account => uint256 amount) public savings;

    function deposit() external payable {
        if (msg.value == 0) revert ZeroAmount();
        savings[msg.sender] += msg.value;
        totalSavings += msg.value;
        emit Deposited(msg.sender, msg.value);
    }

    function withdraw(uint256 amount) external {
        if (amount == 0) revert ZeroAmount();
        if (amount > MAX_WITHDRAWAL) revert WithdrawalLimit(amount, MAX_WITHDRAWAL);
        uint256 available = savings[msg.sender];
        if (amount > available) revert InsufficientSavings(amount, available);

        savings[msg.sender] = available - amount;
        totalSavings -= amount;
        (bool sent,) = payable(msg.sender).call{value: amount}("");
        if (!sent) revert PayoutFailed();
        emit Withdrawn(msg.sender, amount);
    }
}
