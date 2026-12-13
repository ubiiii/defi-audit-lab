// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC20} from "../common/IERC20.sol";

// =====================================================================================
//  INTENTIONALLY VULNERABLE - EDUCATIONAL USE ONLY. NEVER DEPLOY.
//  Bug: signature replay - signed message has no nonce, no chainId, no contract address.
// =====================================================================================

/// @title VulnerableSigVault
/// @notice Users deposit tokens and can authorise gasless withdrawals: they sign
///         (owner, to, amount) off-chain and anyone (a relayer) submits it.
contract VulnerableSigVault {
    IERC20 public immutable token;
    mapping(address => uint256) public balanceOf;

    error BadSignature();
    error TransferFailed();

    constructor(IERC20 token_) {
        token = token_;
    }

    function deposit(uint256 amount) external {
        if (!token.transferFrom(msg.sender, address(this), amount)) revert TransferFailed();
        balanceOf[msg.sender] += amount;
    }

    /// @dev BUG: the digest commits only to (owner, to, amount).
    ///      - No nonce / "used" flag  -> the same signature can be submitted again and again.
    ///      - No chainId               -> valid on every chain / fork where this vault exists.
    ///      - No address(this)         -> valid on every other deployment of this contract.
    ///      - No deadline              -> valid forever.
    ///      Also uses raw `ecrecover` (accepts malleable high-s signatures).
    function withdrawWithSig(address owner, address to, uint256 amount, uint8 v, bytes32 r, bytes32 s) external {
        bytes32 digest = keccak256(
            abi.encodePacked("\x19Ethereum Signed Message:\n32", keccak256(abi.encodePacked(owner, to, amount)))
        );
        if (ecrecover(digest, v, r, s) != owner) revert BadSignature();

        balanceOf[owner] -= amount;
        if (!token.transfer(to, amount)) revert TransferFailed();
    }
}
