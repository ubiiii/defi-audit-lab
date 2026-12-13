// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @notice Interface the lender uses to value LP shares as collateral.
interface ILPPool {
    /// @return ETH value of one LP share, scaled by 1e18.
    function getPrice() external view returns (uint256);
    function transferFrom(address from, address to, uint256 shares) external returns (bool);
    function transfer(address to, uint256 shares) external returns (bool);
}
