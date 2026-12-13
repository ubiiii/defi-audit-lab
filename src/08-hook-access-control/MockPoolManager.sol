// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

// -------------------------------------------------------------------------------------
//  MINIMAL MOCK - NOT Uniswap code. A tiny stand-in for a Uniswap-v4-style singleton
//  "PoolManager" that calls hook contracts around pool actions. Pool math, token
//  settlement, deltas and hook-permission address bits are all intentionally omitted;
//  only the call flow relevant to hook access control is modelled.
// -------------------------------------------------------------------------------------

struct PoolKey {
    address currency0;
    address currency1;
    uint24 fee;
    address hooks;
}

interface IHooks {
    /// @param sender the address that called the manager (a router in practice, NOT the end user)
    function beforeInitialize(address sender, PoolKey calldata key) external returns (bytes4);

    /// @param sender the address that called the manager (a router in practice, NOT the end user)
    /// @param amountSpecified simplified stand-in for v4's SwapParams/BalanceDelta
    function afterSwap(address sender, PoolKey calldata key, int256 amountSpecified, bytes calldata hookData)
        external
        returns (bytes4);
}

contract MockPoolManager {
    mapping(bytes32 => bool) public initialized;

    error PoolAlreadyInitialized();
    error PoolNotInitialized();
    error InvalidHookResponse();

    function poolId(PoolKey memory key) public pure returns (bytes32) {
        return keccak256(abi.encode(key));
    }

    /// @notice Permissionless, like v4: ANYONE can create a pool with ANY tokens and ANY hook.
    function initialize(PoolKey calldata key) external {
        bytes32 id = poolId(key);
        if (initialized[id]) revert PoolAlreadyInitialized();
        initialized[id] = true; // a reverting hook rolls this back
        if (key.hooks != address(0)) {
            if (IHooks(key.hooks).beforeInitialize(msg.sender, key) != IHooks.beforeInitialize.selector) {
                revert InvalidHookResponse();
            }
        }
    }

    function swap(PoolKey calldata key, int256 amountSpecified, bytes calldata hookData) external {
        if (!initialized[poolId(key)]) revert PoolNotInitialized();
        // ... pool math and token settlement omitted in this mock ...
        if (key.hooks != address(0)) {
            if (IHooks(key.hooks).afterSwap(msg.sender, key, amountSpecified, hookData) != IHooks.afterSwap.selector) {
                revert InvalidHookResponse();
            }
        }
    }
}
