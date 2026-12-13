// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {ReentrancyGuard} from "../common/ReentrancyGuard.sol";
import {ILPPool} from "./ILPPool.sol";

/// @title FixedLPPool
/// @notice Fix for read-only reentrancy:
///         1. CEI: all accounting (`totalEth`, `totalSupply`, balances) is final before the ETH
///            transfer, so any view read during the callback is consistent.
///         2. The price view refuses to answer while the pool's lock is held, so integrators
///            can never read a mid-operation value even if a future change breaks (1).
///            (Curve-style fix: integrators can also call a guarded no-op to assert "not locked".)
contract FixedLPPool is ILPPool, ReentrancyGuard {
    uint256 public totalEth;
    uint256 public totalSupply;
    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;

    error ZeroAmount();
    error TransferFailed();
    error ReadDuringReentrancy();

    function addLiquidity() external payable nonReentrant returns (uint256 shares) {
        if (msg.value == 0) revert ZeroAmount();
        shares = totalSupply == 0 ? msg.value : (msg.value * totalSupply) / totalEth;
        totalEth += msg.value;
        totalSupply += shares;
        balanceOf[msg.sender] += shares;
    }

    function removeLiquidity(uint256 shares) external nonReentrant returns (uint256 amount) {
        if (shares == 0) revert ZeroAmount();
        amount = (shares * totalEth) / totalSupply;

        balanceOf[msg.sender] -= shares;
        totalSupply -= shares;
        totalEth -= amount; // effect BEFORE interaction

        (bool ok,) = msg.sender.call{value: amount}("");
        if (!ok) revert TransferFailed();
    }

    function getPrice() external view returns (uint256) {
        if (_reentrancyGuardEntered()) revert ReadDuringReentrancy();
        if (totalSupply == 0) return 1e18;
        return (totalEth * 1e18) / totalSupply;
    }

    function approve(address spender, uint256 shares) external returns (bool) {
        allowance[msg.sender][spender] = shares;
        return true;
    }

    function transfer(address to, uint256 shares) external returns (bool) {
        balanceOf[msg.sender] -= shares;
        balanceOf[to] += shares;
        return true;
    }

    function transferFrom(address from, address to, uint256 shares) external returns (bool) {
        allowance[from][msg.sender] -= shares;
        balanceOf[from] -= shares;
        balanceOf[to] += shares;
        return true;
    }
}
