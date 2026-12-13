// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC20} from "../common/IERC20.sol";
import {ReentrancyGuard} from "../common/ReentrancyGuard.sol";

/// @title FixedVault
/// @notice Fix for VulnerableVault using OpenZeppelin's (v4.9+) "virtual shares" defence,
///         written out by hand:
///         - The vault behaves as if `10**OFFSET` shares and 1 unit of assets always exist.
///           A donation is now shared with those virtual shares, so inflating the price costs
///           the attacker far more than they can steal (the attack becomes unprofitable).
///         - The offset also gives shares extra precision, so rounding a victim to 0 shares
///           would need a donation ~10**OFFSET times larger than the victim's deposit.
///         - Deposits that would mint 0 shares revert (slippage protection for the user).
///         Alternatives: seed the vault with "dead shares" at deployment (mint to address(0)
///         or the deployer), or track assets internally instead of using `balanceOf`.
///         `nonReentrant` is defence in depth against tokens with transfer hooks (ERC-777).
contract FixedVault is ReentrancyGuard {
    uint256 public constant DECIMALS_OFFSET = 6;

    IERC20 public immutable asset;
    uint256 public totalSupply;
    mapping(address => uint256) public balanceOf;

    error TransferFailed();
    error ZeroShares();
    error ZeroAssets();

    constructor(IERC20 asset_) {
        asset = asset_;
    }

    function totalAssets() public view returns (uint256) {
        return asset.balanceOf(address(this));
    }

    /// @dev Rounds down (in favour of the vault).
    function convertToShares(uint256 assets) public view returns (uint256) {
        return (assets * (totalSupply + 10 ** DECIMALS_OFFSET)) / (totalAssets() + 1);
    }

    /// @dev Rounds down (in favour of the vault).
    function convertToAssets(uint256 shares) public view returns (uint256) {
        return (shares * (totalAssets() + 1)) / (totalSupply + 10 ** DECIMALS_OFFSET);
    }

    function deposit(uint256 assets, address receiver) external nonReentrant returns (uint256 shares) {
        shares = convertToShares(assets);
        if (shares == 0) revert ZeroShares();
        if (!asset.transferFrom(msg.sender, address(this), assets)) revert TransferFailed();
        totalSupply += shares;
        balanceOf[receiver] += shares;
    }

    function redeem(uint256 shares, address receiver) external nonReentrant returns (uint256 assets) {
        assets = convertToAssets(shares);
        if (assets == 0) revert ZeroAssets();
        balanceOf[msg.sender] -= shares;
        totalSupply -= shares;
        if (!asset.transfer(receiver, assets)) revert TransferFailed();
    }
}
