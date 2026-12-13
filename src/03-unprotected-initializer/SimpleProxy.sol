// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @title SimpleProxy
/// @notice Minimal EIP-1967 proxy: stores the implementation address in the standard slot and
///         delegatecalls everything to it. Upgrade logic lives in the implementation (UUPS-style).
///         Because the proxy's constructor cannot run the implementation's constructor in the
///         proxy's storage context, state must be set up via an `initialize` function instead.
contract SimpleProxy {
    /// @dev bytes32(uint256(keccak256("eip1967.proxy.implementation")) - 1)
    bytes32 internal constant IMPLEMENTATION_SLOT = 0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc;

    error InitFailed();

    /// @param initData If non-empty, delegatecalled atomically at deployment (prevents front-running).
    constructor(address implementation, bytes memory initData) {
        assembly {
            sstore(IMPLEMENTATION_SLOT, implementation)
        }
        if (initData.length > 0) {
            (bool ok,) = implementation.delegatecall(initData);
            if (!ok) revert InitFailed();
        }
    }

    fallback() external payable {
        assembly {
            let impl := sload(IMPLEMENTATION_SLOT)
            calldatacopy(0, 0, calldatasize())
            let ok := delegatecall(gas(), impl, 0, calldatasize(), 0, 0)
            returndatacopy(0, 0, returndatasize())
            switch ok
            case 0 { revert(0, returndatasize()) }
            default { return(0, returndatasize()) }
        }
    }

    receive() external payable {}
}
