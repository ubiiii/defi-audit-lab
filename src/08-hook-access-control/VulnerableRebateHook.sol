// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC20} from "../common/IERC20.sol";
import {IHooks, PoolKey} from "./MockPoolManager.sol";

// =====================================================================================
//  INTENTIONALLY VULNERABLE - EDUCATIONAL USE ONLY. NEVER DEPLOY.
//  Bugs: (1) hook callbacks callable by anyone (no `msg.sender == poolManager` check),
//        (2) hook serves ANY pool that names it, including attacker-created pools of
//            worthless tokens.
// =====================================================================================

/// @title VulnerableRebateHook
/// @notice Pays traders a 0.1% rebate (in a reward token held by the hook) on swap volume.
///         The trader is taken from `hookData` because `sender` is the router, not the user.
contract VulnerableRebateHook is IHooks {
    uint256 public constant REBATE_BPS = 10;

    address public immutable poolManager; // stored... but never enforced
    IERC20 public immutable rewardToken;

    error TransferFailed();

    constructor(address poolManager_, IERC20 rewardToken_) {
        poolManager = poolManager_;
        rewardToken = rewardToken_;
    }

    /// @dev BUG (2): accepts every pool. Pool creation is permissionless, so an attacker can
    ///      create (FAKE_A, FAKE_B, hooks = this) and "trade" unlimited worthless volume.
    function beforeInitialize(address, PoolKey calldata) external pure returns (bytes4) {
        return IHooks.beforeInitialize.selector;
    }

    /// @dev BUG (1): no `msg.sender == poolManager` check. Anyone can call this directly with
    ///      a made-up `amountSpecified` and `hookData` and be paid a rebate for a swap that
    ///      never happened.
    function afterSwap(address, PoolKey calldata, int256 amountSpecified, bytes calldata hookData)
        external
        returns (bytes4)
    {
        address trader = abi.decode(hookData, (address));
        uint256 volume = amountSpecified < 0 ? uint256(-amountSpecified) : uint256(amountSpecified);
        uint256 rebate = (volume * REBATE_BPS) / 10_000;

        uint256 available = rewardToken.balanceOf(address(this));
        if (rebate > available) rebate = available;
        if (rebate > 0 && !rewardToken.transfer(trader, rebate)) revert TransferFailed();
        return IHooks.afterSwap.selector;
    }
}
