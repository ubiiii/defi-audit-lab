// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {ReentrancyGuard} from "../common/ReentrancyGuard.sol";

/// @title FixedBank
/// @notice Fix for VulnerableBank / PartiallyGuardedBank:
///         1. Checks-Effects-Interactions: debit the balance BEFORE sending ETH, so a
///            re-entrant call sees the already-updated state.
///         2. Defence in depth: one shared `nonReentrant` lock on EVERY function that touches
///            `balances`, so cross-function re-entry is blocked too.
contract FixedBank is ReentrancyGuard {
    mapping(address => uint256) public balances;

    error InsufficientBalance();
    error TransferFailed();

    function deposit() external payable nonReentrant {
        balances[msg.sender] += msg.value;
    }

    function withdrawAll() external nonReentrant {
        uint256 amount = balances[msg.sender];
        if (amount == 0) revert InsufficientBalance();
        balances[msg.sender] = 0; // Effect first

        (bool ok,) = msg.sender.call{value: amount}(""); // Interaction last
        if (!ok) revert TransferFailed();
    }

    function transfer(address to, uint256 amount) external nonReentrant {
        if (balances[msg.sender] < amount) revert InsufficientBalance();
        balances[msg.sender] -= amount;
        balances[to] += amount;
    }
}
