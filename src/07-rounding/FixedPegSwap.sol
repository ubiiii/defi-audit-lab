// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC20} from "../common/IERC20.sol";

/// @title FixedPegSwap
/// @notice Fix for VulnerablePegSwap:
///         1. Multiply before divide when computing the fee, and round the fee UP.
///         2. Round every amount the user PAYS up (ceilDiv) and every amount the user
///            RECEIVES down, so rounding error always accrues to the protocol.
///         3. Reject zero-input / zero-output trades.
///         Invariant: gemReserve * SCALE + stableReserve never decreases through a swap.
contract FixedPegSwap {
    uint256 public constant SCALE = 1e12;
    uint256 public constant FEE_BPS = 10;

    IERC20 public immutable gem;
    IERC20 public immutable stable;
    uint256 public feesCollected;

    error TransferFailed();
    error ZeroAmount();

    constructor(IERC20 gem_, IERC20 stable_) {
        gem = gem_;
        stable = stable_;
    }

    function sellGem(uint256 gemIn) external returns (uint256 stableOut) {
        uint256 fee = _ceilDiv(gemIn * FEE_BPS, 10_000);
        stableOut = (gemIn - fee) * SCALE;
        if (stableOut == 0) revert ZeroAmount();
        feesCollected += fee;
        _pull(gem, gemIn);
        _push(stable, stableOut);
    }

    function buyStableExactOut(uint256 stableOut) external returns (uint256 gemIn) {
        if (stableOut == 0) revert ZeroAmount();
        uint256 gemNet = _ceilDiv(stableOut, SCALE);
        uint256 fee = _ceilDiv(gemNet * FEE_BPS, 10_000);
        gemIn = gemNet + fee;
        feesCollected += fee;
        _pull(gem, gemIn);
        _push(stable, stableOut);
    }

    function _ceilDiv(uint256 a, uint256 b) private pure returns (uint256) {
        return a == 0 ? 0 : (a - 1) / b + 1;
    }

    function _pull(IERC20 token, uint256 amount) private {
        if (!token.transferFrom(msg.sender, address(this), amount)) revert TransferFailed();
    }

    function _push(IERC20 token, uint256 amount) private {
        if (!token.transfer(msg.sender, amount)) revert TransferFailed();
    }
}
