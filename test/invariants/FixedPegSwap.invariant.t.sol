// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {MockERC20} from "../../src/common/MockERC20.sol";
import {FixedPegSwap} from "../../src/07-rounding/FixedPegSwap.sol";

/// @notice Random exact-in and exact-out swaps of any size, tracking whether the protocol's
///         reserve value (in 18-decimal units) ever went down.
contract PegSwapHandler is Test {
    FixedPegSwap public swap;
    MockERC20 public gem;
    MockERC20 public stable;
    uint256 public lastValue;
    bool public valueDecreased;

    constructor(FixedPegSwap swap_, MockERC20 gem_, MockERC20 stable_) {
        swap = swap_;
        gem = gem_;
        stable = stable_;
        gem.approve(address(swap_), type(uint256).max);
        stable.approve(address(swap_), type(uint256).max);
        lastValue = reserveValue();
    }

    function reserveValue() public view returns (uint256) {
        return gem.balanceOf(address(swap)) * swap.SCALE() + stable.balanceOf(address(swap));
    }

    function _check() internal {
        uint256 v = reserveValue();
        if (v < lastValue) valueDecreased = true;
        lastValue = v;
    }

    function sellGem(uint256 gemIn) external {
        gemIn = bound(gemIn, 2, 10_000e6);
        gem.mint(address(this), gemIn);
        swap.sellGem(gemIn);
        _check();
    }

    function buyStableExactOut(uint256 stableOut) external {
        stableOut = bound(stableOut, 1, 10_000e18);
        gem.mint(address(this), 20_000e6);
        swap.buyStableExactOut(stableOut);
        _check();
    }
}

contract FixedPegSwapInvariantTest is Test {
    FixedPegSwap internal swap;
    PegSwapHandler internal handler;

    function setUp() public {
        MockERC20 gem = new MockERC20("Gem", "GEM", 6);
        MockERC20 stable = new MockERC20("Stable", "STB", 18);
        swap = new FixedPegSwap(gem, stable);
        gem.mint(address(swap), 10_000_000e6);
        stable.mint(address(swap), 10_000_000e18);
        handler = new PegSwapHandler(swap, gem, stable);
        targetContract(address(handler));
    }

    /// @dev Rounding never favours the trader: protocol value is monotonically non-decreasing.
    function invariant_reserveValueNeverDecreases() public view {
        assertFalse(handler.valueDecreased());
    }
}
