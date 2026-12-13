// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {MockERC20} from "./MockERC20.sol";

/// @notice ERC-20 that burns a fee (in basis points) on every transfer, like several
///         real "deflationary"/"tax" tokens. The recipient receives LESS than `amount`.
contract FeeOnTransferToken is MockERC20 {
    uint256 public immutable feeBps;

    constructor(uint256 feeBps_) MockERC20("Fee Token", "FEE", 18) {
        feeBps = feeBps_;
    }

    function _transfer(address from, address to, uint256 amount) internal override {
        uint256 fee = (amount * feeBps) / 10_000;
        balanceOf[from] -= amount;
        balanceOf[to] += amount - fee;
        totalSupply -= fee; // fee is burned
        emit Transfer(from, to, amount - fee);
        emit Transfer(from, address(0), fee);
    }
}
