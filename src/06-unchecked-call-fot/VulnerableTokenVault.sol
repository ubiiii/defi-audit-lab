// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC20} from "../common/IERC20.sol";

// =====================================================================================
//  INTENTIONALLY VULNERABLE - EDUCATIONAL USE ONLY. NEVER DEPLOY.
//  Bugs: (1) unchecked low-level call return value,
//        (2) credits the requested amount instead of the amount actually received
//            (breaks with fee-on-transfer / deflationary tokens).
// =====================================================================================

/// @title VulnerableTokenVault
/// @notice Simple custody vault for one ERC-20.
contract VulnerableTokenVault {
    IERC20 public immutable token;
    mapping(address => uint256) public balanceOf;
    uint256 public totalCredited;

    error TransferFailed();

    constructor(IERC20 token_) {
        token = token_;
    }

    /// @dev BUG (1): `call` never bubbles a revert - it returns `success = false`, which is
    ///      ignored. If `transferFrom` reverts (no balance / no allowance) or returns `false`,
    ///      the depositor is still credited. Anyone can mint themselves vault balance for free.
    /// @dev BUG (2): credits `amount`, but a fee-on-transfer token delivers `amount - fee`.
    ///      Every deposit makes the vault a little more insolvent; late withdrawers eat the loss.
    function deposit(uint256 amount) external {
        // Hand-rolled "safe" transfer that is not safe at all.
        address(token).call(abi.encodeWithSelector(IERC20.transferFrom.selector, msg.sender, address(this), amount));

        balanceOf[msg.sender] += amount;
        totalCredited += amount;
    }

    function withdraw(uint256 amount) external {
        balanceOf[msg.sender] -= amount;
        totalCredited -= amount;
        if (!token.transfer(msg.sender, amount)) revert TransferFailed();
    }
}
