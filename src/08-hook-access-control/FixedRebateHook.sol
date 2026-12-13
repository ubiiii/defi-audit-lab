// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC20} from "../common/IERC20.sol";
import {IHooks, PoolKey} from "./MockPoolManager.sol";

/// @title FixedRebateHook
/// @notice Fix for VulnerableRebateHook:
///         1. `onlyPoolManager` on every callback: only the singleton manager may invoke hooks.
///         2. Pool allowlisting at `beforeInitialize`: only the hook owner may create pools
///            that use this hook, so nobody can attach it to a pool of worthless tokens.
///         3. Defence in depth: rebates only for pools recorded as registered.
///         Remaining design caveat (documented, not fixed here): `hookData` is user-supplied,
///         so the rebate recipient is self-declared; pair rebates with real swap fees paid
///         (the attack must cost more than it earns) or verify the trader via a trusted router.
contract FixedRebateHook is IHooks {
    uint256 public constant REBATE_BPS = 10;

    address public immutable poolManager;
    address public immutable owner;
    IERC20 public immutable rewardToken;
    mapping(bytes32 => bool) public registeredPool;

    error NotPoolManager();
    error PoolNotAllowed();
    error TransferFailed();

    modifier onlyPoolManager() {
        if (msg.sender != poolManager) revert NotPoolManager();
        _;
    }

    constructor(address poolManager_, IERC20 rewardToken_, address owner_) {
        poolManager = poolManager_;
        rewardToken = rewardToken_;
        owner = owner_;
    }

    function beforeInitialize(address sender, PoolKey calldata key) external onlyPoolManager returns (bytes4) {
        if (sender != owner) revert PoolNotAllowed();
        registeredPool[keccak256(abi.encode(key))] = true;
        return IHooks.beforeInitialize.selector;
    }

    function afterSwap(address, PoolKey calldata key, int256 amountSpecified, bytes calldata hookData)
        external
        onlyPoolManager
        returns (bytes4)
    {
        if (!registeredPool[keccak256(abi.encode(key))]) revert PoolNotAllowed();

        address trader = abi.decode(hookData, (address));
        uint256 volume = amountSpecified < 0 ? uint256(-amountSpecified) : uint256(amountSpecified);
        uint256 rebate = (volume * REBATE_BPS) / 10_000;

        uint256 available = rewardToken.balanceOf(address(this));
        if (rebate > available) rebate = available;
        if (rebate > 0 && !rewardToken.transfer(trader, rebate)) revert TransferFailed();
        return IHooks.afterSwap.selector;
    }
}
