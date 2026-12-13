// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {ReentrancyGuard} from "../common/ReentrancyGuard.sol";

// =====================================================================================
//  INTENTIONALLY VULNERABLE - EDUCATIONAL USE ONLY. NEVER DEPLOY.
//  Bug: cross-function reentrancy that survives an *incomplete* fix.
// =====================================================================================

/// @title PartiallyGuardedBank
/// @notice A common "fix" for VulnerableBank: slap `nonReentrant` on `withdrawAll` only.
///         The recursive withdraw is now blocked, but `transfer` shares the same state
///         (`balances`) and is NOT guarded, so the attacker re-enters *it* instead and moves
///         the not-yet-debited balance to an accomplice, who withdraws it later.
contract PartiallyGuardedBank is ReentrancyGuard {
    mapping(address => uint256) public balances;

    error InsufficientBalance();
    error TransferFailed();

    function deposit() external payable {
        balances[msg.sender] += msg.value;
    }

    function withdrawAll() external nonReentrant {
        uint256 amount = balances[msg.sender];
        if (amount == 0) revert InsufficientBalance();

        (bool ok,) = msg.sender.call{value: amount}(""); // control handed to caller...
        if (!ok) revert TransferFailed();

        balances[msg.sender] = 0; // ...before this runs
    }

    /// @dev BUG: not guarded, and reads/writes the same `balances` mapping.
    function transfer(address to, uint256 amount) external {
        if (balances[msg.sender] < amount) revert InsufficientBalance();
        balances[msg.sender] -= amount;
        balances[to] += amount;
    }
}
