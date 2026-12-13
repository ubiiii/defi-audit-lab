// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC20} from "../common/IERC20.sol";
import {SafeTransferLib} from "../common/SafeTransferLib.sol";
import {ReentrancyGuard} from "../common/ReentrancyGuard.sol";

/// @title FixedTokenVault
/// @notice Fix for VulnerableTokenVault:
///         1. SafeTransferLib: revert unless the call succeeded AND returned true/nothing AND
///            the token address has code.
///         2. Balance-delta accounting: credit what actually arrived
///            (`balanceAfter - balanceBefore`), not what was requested.
///         3. `nonReentrant`, because balance-delta accounting can be gamed by tokens with
///            transfer hooks (ERC-777) that re-enter between the two balance reads.
contract FixedTokenVault is ReentrancyGuard {
    using SafeTransferLib for address;

    IERC20 public immutable token;
    mapping(address => uint256) public balanceOf;
    uint256 public totalCredited;

    error ZeroDeposit();

    constructor(IERC20 token_) {
        token = token_;
    }

    function deposit(uint256 amount) external nonReentrant returns (uint256 received) {
        uint256 before = token.balanceOf(address(this));
        address(token).safeTransferFrom(msg.sender, address(this), amount);
        received = token.balanceOf(address(this)) - before;
        if (received == 0) revert ZeroDeposit();

        balanceOf[msg.sender] += received;
        totalCredited += received;
    }

    /// @dev The user's ledger balance is debited by `amount`; with a fee-on-transfer token the
    ///      user receives `amount - fee`. The fee is the token's, the vault stays solvent.
    function withdraw(uint256 amount) external nonReentrant {
        balanceOf[msg.sender] -= amount;
        totalCredited -= amount;
        address(token).safeTransfer(msg.sender, amount);
    }
}
