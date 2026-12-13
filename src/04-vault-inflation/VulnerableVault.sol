// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC20} from "../common/IERC20.sol";

// =====================================================================================
//  INTENTIONALLY VULNERABLE - EDUCATIONAL USE ONLY. NEVER DEPLOY.
//  Bug: ERC-4626 first-depositor / share-price inflation attack.
// =====================================================================================

/// @title VulnerableVault
/// @notice ERC-4626-style vault (deposit/redeem subset). Shares are an internal ledger.
contract VulnerableVault {
    IERC20 public immutable asset;
    uint256 public totalSupply;
    mapping(address => uint256) public balanceOf;

    error TransferFailed();

    constructor(IERC20 asset_) {
        asset = asset_;
    }

    /// @dev Uses the token balance, so anyone can raise it with a plain `transfer` ("donation")
    ///      without receiving shares.
    function totalAssets() public view returns (uint256) {
        return asset.balanceOf(address(this));
    }

    /// @dev BUG (1): naive conversion with no virtual shares/assets. When totalSupply is tiny
    ///      (e.g. 1 wei of shares) and totalAssets has been inflated by a donation, the
    ///      division rounds a victim's deposit down to ZERO shares.
    function convertToShares(uint256 assets) public view returns (uint256) {
        uint256 supply = totalSupply;
        return supply == 0 ? assets : (assets * supply) / totalAssets();
    }

    function convertToAssets(uint256 shares) public view returns (uint256) {
        uint256 supply = totalSupply;
        return supply == 0 ? shares : (shares * totalAssets()) / supply;
    }

    /// @dev BUG (2): a deposit that mints 0 shares is accepted - the victim's assets are
    ///      silently gifted to existing shareholders (the attacker).
    function deposit(uint256 assets, address receiver) external returns (uint256 shares) {
        shares = convertToShares(assets);
        if (!asset.transferFrom(msg.sender, address(this), assets)) revert TransferFailed();
        totalSupply += shares;
        balanceOf[receiver] += shares;
    }

    function redeem(uint256 shares, address receiver) external returns (uint256 assets) {
        assets = convertToAssets(shares);
        balanceOf[msg.sender] -= shares;
        totalSupply -= shares;
        if (!asset.transfer(receiver, assets)) revert TransferFailed();
    }
}
