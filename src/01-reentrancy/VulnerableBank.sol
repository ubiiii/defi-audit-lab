// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

// =====================================================================================
//  INTENTIONALLY VULNERABLE - EDUCATIONAL USE ONLY. NEVER DEPLOY.
//  Bug: classic + cross-function reentrancy (external call before state update).
// =====================================================================================

/// @title VulnerableBank
/// @notice ETH bank where users deposit, withdraw, and transfer internal balances.
contract VulnerableBank {
    mapping(address => uint256) public balances;

    error InsufficientBalance();
    error TransferFailed();

    function deposit() external payable {
        balances[msg.sender] += msg.value;
    }

    /// @dev BUG: Interactions happen before Effects. The ETH transfer hands control to
    ///      `msg.sender` (its receive/fallback runs) while `balances[msg.sender]` still
    ///      holds the old value, so the caller can re-enter `withdrawAll` (classic) or
    ///      `transfer` (cross-function) and spend the same balance again.
    function withdrawAll() external {
        uint256 amount = balances[msg.sender];
        if (amount == 0) revert InsufficientBalance();

        (bool ok,) = msg.sender.call{value: amount}("");
        if (!ok) revert TransferFailed();

        balances[msg.sender] = 0; // Effect applied too late
    }

    function transfer(address to, uint256 amount) external {
        if (balances[msg.sender] < amount) revert InsufficientBalance();
        balances[msg.sender] -= amount;
        balances[to] += amount;
    }
}
