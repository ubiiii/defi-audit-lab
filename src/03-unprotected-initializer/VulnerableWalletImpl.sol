// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

// =====================================================================================
//  INTENTIONALLY VULNERABLE - EDUCATIONAL USE ONLY. NEVER DEPLOY.
//  Bug: unprotected initializer - `initialize` can be called again by anyone.
// =====================================================================================

/// @title VulnerableWalletImpl
/// @notice Implementation contract for an upgradeable ETH wallet used behind SimpleProxy.
contract VulnerableWalletImpl {
    bytes32 internal constant IMPLEMENTATION_SLOT = 0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc;

    address public owner;

    error NotOwner();
    error TransferFailed();

    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner();
        _;
    }

    /// @dev BUG: no "already initialized" check and no access control. The proxy's deployer
    ///      calls this once to set the owner, but anyone can call it again later (or first,
    ///      by front-running a non-atomic deployment) and overwrite `owner`.
    ///      The implementation contract itself is also left uninitialised and claimable.
    function initialize(address owner_) external {
        owner = owner_;
    }

    function withdraw(address payable to, uint256 amount) external onlyOwner {
        (bool ok,) = to.call{value: amount}("");
        if (!ok) revert TransferFailed();
    }

    /// @notice Owner-gated upgrade: whoever hijacks `owner` can also swap in arbitrary code.
    function upgradeTo(address newImplementation) external onlyOwner {
        assembly {
            sstore(IMPLEMENTATION_SLOT, newImplementation)
        }
    }

    receive() external payable {}
}
