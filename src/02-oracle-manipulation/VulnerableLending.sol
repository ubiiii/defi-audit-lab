// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC20} from "../common/IERC20.sol";
import {SimpleAMM} from "./SimpleAMM.sol";

// =====================================================================================
//  INTENTIONALLY VULNERABLE - EDUCATIONAL USE ONLY. NEVER DEPLOY.
//  Bug: collateral priced with the AMM's spot reserve ratio (manipulable in one tx).
// =====================================================================================

/// @title VulnerableLending
/// @notice Deposit `collateral` (token0 of the AMM), borrow `debtToken` (token1) up to 75% LTV.
contract VulnerableLending {
    uint256 public constant LTV_BPS = 7_500;

    IERC20 public immutable collateral;
    IERC20 public immutable debtToken;
    SimpleAMM public immutable amm;

    mapping(address => uint256) public collateralOf;
    mapping(address => uint256) public debtOf;

    error ExceedsLtv();
    error TransferFailed();

    constructor(SimpleAMM amm_) {
        amm = amm_;
        collateral = amm_.token0();
        debtToken = amm_.token1();
    }

    function deposit(uint256 amount) external {
        if (!collateral.transferFrom(msg.sender, address(this), amount)) revert TransferFailed();
        collateralOf[msg.sender] += amount;
    }

    /// @dev BUG: `amm.spotPrice()` is reserve1 / reserve0 *right now*. An attacker can buy
    ///      token0 with a huge (flash-loaned) amount of token1 in the same transaction,
    ///      multiplying the spot price, borrow against the inflated value, and repay the
    ///      flash loan from the proceeds. The protocol is left with bad debt.
    function collateralValue(address user) public view returns (uint256) {
        return (collateralOf[user] * amm.spotPrice()) / 1e18;
    }

    function maxBorrow(address user) public view returns (uint256) {
        uint256 limit = (collateralValue(user) * LTV_BPS) / 10_000;
        return limit > debtOf[user] ? limit - debtOf[user] : 0;
    }

    function borrow(uint256 amount) external {
        if (amount > maxBorrow(msg.sender)) revert ExceedsLtv();
        debtOf[msg.sender] += amount;
        if (!debtToken.transfer(msg.sender, amount)) revert TransferFailed();
    }
}
