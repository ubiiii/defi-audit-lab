// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @title FixedWalletImpl
/// @notice Fix for VulnerableWalletImpl:
///         1. `initializer` guard: initialisation can succeed exactly once per storage context.
///         2. The constructor locks the *implementation's own* storage (`_disableInitializers`
///            pattern) so nobody can claim ownership of the bare implementation.
///         3. Zero-address owner rejected.
///         4. Deploy the proxy with init calldata in the constructor (see SimpleProxy) so
///            deployment and initialisation are atomic and cannot be front-run.
contract FixedWalletImpl {
    bytes32 internal constant IMPLEMENTATION_SLOT = 0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc;

    address public owner;
    bool public initialized;

    error NotOwner();
    error AlreadyInitialized();
    error ZeroAddress();
    error TransferFailed();

    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner();
        _;
    }

    modifier initializer() {
        if (initialized) revert AlreadyInitialized();
        initialized = true;
        _;
    }

    constructor() {
        initialized = true; // lock the implementation; proxies have their own (fresh) storage
    }

    function initialize(address owner_) external initializer {
        if (owner_ == address(0)) revert ZeroAddress();
        owner = owner_;
    }

    function withdraw(address payable to, uint256 amount) external onlyOwner {
        (bool ok,) = to.call{value: amount}("");
        if (!ok) revert TransferFailed();
    }

    function upgradeTo(address newImplementation) external onlyOwner {
        if (newImplementation.code.length == 0) revert ZeroAddress();
        assembly {
            sstore(IMPLEMENTATION_SLOT, newImplementation)
        }
    }

    receive() external payable {}
}
