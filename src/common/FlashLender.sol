// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC20} from "./IERC20.sol";

interface IFlashBorrower {
    function onFlashLoan(uint256 amount, bytes calldata data) external;
}

/// @notice Zero-fee flash lender used by exploit PoCs to model "attacker has unlimited
///         capital for one transaction" (Aave/Balancer/Uniswap flash swaps in the real world).
contract FlashLender {
    IERC20 public immutable token;

    error NotRepaid();
    error TransferFailed();

    constructor(IERC20 token_) {
        token = token_;
    }

    function flashLoan(IFlashBorrower receiver, uint256 amount, bytes calldata data) external {
        uint256 balanceBefore = token.balanceOf(address(this));
        if (!token.transfer(address(receiver), amount)) revert TransferFailed();
        receiver.onFlashLoan(amount, data);
        if (token.balanceOf(address(this)) < balanceBefore) revert NotRepaid();
    }
}
