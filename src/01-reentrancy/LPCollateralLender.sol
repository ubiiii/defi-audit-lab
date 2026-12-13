// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC20} from "../common/IERC20.sol";
import {ILPPool} from "./ILPPool.sol";

/// @title LPCollateralLender
/// @notice Third-party lender that accepts LP shares as collateral and values them with
///         `pool.getPrice()`. This contract has no bug of its own; it is the *victim* of
///         read-only reentrancy in whichever pool it integrates.
/// @dev For simplicity the loan token is valued 1:1 with ETH (1e18 loan units == 1 ETH).
contract LPCollateralLender {
    uint256 public constant LTV_BPS = 8_000; // borrow up to 80% of collateral value

    ILPPool public immutable pool;
    IERC20 public immutable loanToken;

    mapping(address => uint256) public collateralShares;
    mapping(address => uint256) public debt;

    error ExceedsLtv();
    error TransferFailed();

    constructor(ILPPool pool_, IERC20 loanToken_) {
        pool = pool_;
        loanToken = loanToken_;
    }

    function depositCollateral(uint256 shares) external {
        if (!pool.transferFrom(msg.sender, address(this), shares)) revert TransferFailed();
        collateralShares[msg.sender] += shares;
    }

    function maxBorrow(address user) public view returns (uint256) {
        // Multiply before dividing to avoid precision loss.
        uint256 limit = (collateralShares[user] * pool.getPrice() * LTV_BPS) / (1e18 * 10_000);
        return limit > debt[user] ? limit - debt[user] : 0;
    }

    function borrow(uint256 amount) external {
        if (amount > maxBorrow(msg.sender)) revert ExceedsLtv();
        debt[msg.sender] += amount;
        if (!loanToken.transfer(msg.sender, amount)) revert TransferFailed();
    }
}
