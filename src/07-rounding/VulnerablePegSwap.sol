// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC20} from "../common/IERC20.sol";

// =====================================================================================
//  INTENTIONALLY VULNERABLE - EDUCATIONAL USE ONLY. NEVER DEPLOY.
//  Bugs: rounding in the user's favour + divide-before-multiply precision loss.
// =====================================================================================

/// @title VulnerablePegSwap
/// @notice PSM-style 1:1 swap between a 6-decimal "gem" (USDC-like) and an 18-decimal
///         stablecoin (DAI-like), with a 0.1% fee taken in gem. 1 gem unit == 1e12 stable units.
contract VulnerablePegSwap {
    uint256 public constant SCALE = 1e12; // 10**(18 - 6)
    uint256 public constant FEE_BPS = 10; // 0.1%

    IERC20 public immutable gem;
    IERC20 public immutable stable;
    uint256 public feesCollected; // in gem units

    error TransferFailed();

    constructor(IERC20 gem_, IERC20 stable_) {
        gem = gem_;
        stable = stable_;
    }

    /// @notice Exact-in: sell `gemIn` gem, receive stable.
    /// @dev BUG (divide-before-multiply): `gemIn / 10_000 * FEE_BPS` truncates first, so any
    ///      trade under 10_000 gem units (0.01 USDC) pays zero fee and every trade loses up to
    ///      ~FEE_BPS units of fee. Splitting a trade into small pieces evades the fee entirely.
    function sellGem(uint256 gemIn) external returns (uint256 stableOut) {
        uint256 fee = gemIn / 10_000 * FEE_BPS;
        stableOut = (gemIn - fee) * SCALE;
        feesCollected += fee;
        _pull(gem, gemIn);
        _push(stable, stableOut);
    }

    /// @notice Exact-out: receive exactly `stableOut` stable, pay the required gem.
    /// @dev BUG (rounding direction): the INPUT the user must pay is rounded DOWN.
    ///      For `stableOut < 1e12` the required gem is 0 - the user is paid for nothing.
    ///      In general every call leaks up to (1e12 - 1) stable units to the caller.
    ///      Rule: round amounts the user PAYS up, amounts the user RECEIVES down.
    function buyStableExactOut(uint256 stableOut) external returns (uint256 gemIn) {
        uint256 gemNet = stableOut / SCALE;
        uint256 fee = gemNet / 10_000 * FEE_BPS;
        gemIn = gemNet + fee;
        feesCollected += fee;
        _pull(gem, gemIn);
        _push(stable, stableOut);
    }

    function _pull(IERC20 token, uint256 amount) private {
        if (!token.transferFrom(msg.sender, address(this), amount)) revert TransferFailed();
    }

    function _push(IERC20 token, uint256 amount) private {
        if (!token.transfer(msg.sender, amount)) revert TransferFailed();
    }
}
