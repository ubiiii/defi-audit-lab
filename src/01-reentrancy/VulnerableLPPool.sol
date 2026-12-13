// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {ReentrancyGuard} from "../common/ReentrancyGuard.sol";
import {ILPPool} from "./ILPPool.sol";

// =====================================================================================
//  INTENTIONALLY VULNERABLE - EDUCATIONAL USE ONLY. NEVER DEPLOY.
//  Bug: read-only reentrancy. State-changing functions ARE guarded, but the pool sends
//  ETH while its accounting is half-updated, and the public price view is unguarded.
// =====================================================================================

/// @title VulnerableLPPool
/// @notice Single-asset ETH liquidity pool issuing LP shares. Other protocols read
///         `getPrice()` to value those shares (e.g. as lending collateral).
contract VulnerableLPPool is ILPPool, ReentrancyGuard {
    uint256 public totalEth; // internal accounting of ETH backing the shares
    uint256 public totalSupply;
    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;

    error ZeroAmount();
    error TransferFailed();

    function addLiquidity() external payable nonReentrant returns (uint256 shares) {
        if (msg.value == 0) revert ZeroAmount();
        shares = totalSupply == 0 ? msg.value : (msg.value * totalSupply) / totalEth;
        totalEth += msg.value;
        totalSupply += shares;
        balanceOf[msg.sender] += shares;
    }

    /// @dev BUG: shares are burned, then ETH is sent, and only THEN is `totalEth` reduced.
    ///      During the ETH transfer the receiver's code runs and observes
    ///      `totalEth` (old, high) / `totalSupply` (new, low)  =>  an inflated `getPrice()`.
    ///      `nonReentrant` does not help: the attacker never re-enters the pool's
    ///      state-changing functions, it calls a *different protocol* that reads the view.
    function removeLiquidity(uint256 shares) external nonReentrant returns (uint256 amount) {
        if (shares == 0) revert ZeroAmount();
        amount = (shares * totalEth) / totalSupply;

        balanceOf[msg.sender] -= shares;
        totalSupply -= shares;

        (bool ok,) = msg.sender.call{value: amount}(""); // <-- external call mid-update
        if (!ok) revert TransferFailed();

        totalEth -= amount; // <-- too late
    }

    /// @dev Unguarded view: returns garbage while `removeLiquidity` is mid-flight.
    function getPrice() external view returns (uint256) {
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
