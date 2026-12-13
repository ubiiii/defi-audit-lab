// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC20} from "../common/IERC20.sol";

/// @title SimpleAMM
/// @notice Minimal Uniswap-v2-style constant-product pool (x * y = k, 0.3% fee).
///         The AMM itself is fine; the bug is in protocols that treat its *instantaneous*
///         reserve ratio as a trustworthy price.
contract SimpleAMM {
    IERC20 public immutable token0; // e.g. collateral asset (WETH-like)
    IERC20 public immutable token1; // e.g. stablecoin
    uint256 public reserve0;
    uint256 public reserve1;

    error InvalidToken();
    error Slippage();
    error TransferFailed();

    constructor(IERC20 token0_, IERC20 token1_) {
        token0 = token0_;
        token1 = token1_;
    }

    /// @notice Seed or add liquidity (no LP shares - liquidity provision is out of scope here).
    function addLiquidity(uint256 amount0, uint256 amount1) external {
        _pull(token0, amount0);
        _pull(token1, amount1);
        reserve0 += amount0;
        reserve1 += amount1;
    }

    function getAmountOut(uint256 amountIn, uint256 reserveIn, uint256 reserveOut) public pure returns (uint256) {
        uint256 amountInWithFee = amountIn * 997;
        return (amountInWithFee * reserveOut) / (reserveIn * 1000 + amountInWithFee);
    }

    function swap(IERC20 tokenIn, uint256 amountIn, uint256 minOut) external returns (uint256 amountOut) {
        bool zeroForOne;
        if (tokenIn == token0) zeroForOne = true;
        else if (tokenIn != token1) revert InvalidToken();

        _pull(tokenIn, amountIn);
        if (zeroForOne) {
            amountOut = getAmountOut(amountIn, reserve0, reserve1);
            reserve0 += amountIn;
            reserve1 -= amountOut;
            if (amountOut < minOut) revert Slippage();
            if (!token1.transfer(msg.sender, amountOut)) revert TransferFailed();
        } else {
            amountOut = getAmountOut(amountIn, reserve1, reserve0);
            reserve1 += amountIn;
            reserve0 -= amountOut;
            if (amountOut < minOut) revert Slippage();
            if (!token0.transfer(msg.sender, amountOut)) revert TransferFailed();
        }
    }

    /// @notice Instantaneous price of token0 in token1, scaled 1e18. Trivially movable
    ///         within a single transaction by anyone with enough capital (or a flash loan).
    function spotPrice() external view returns (uint256) {
        return (reserve1 * 1e18) / reserve0;
    }

    function _pull(IERC20 token, uint256 amount) private {
        if (!token.transferFrom(msg.sender, address(this), amount)) revert TransferFailed();
    }
}
