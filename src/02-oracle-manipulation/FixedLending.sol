// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC20} from "../common/IERC20.sol";
import {IPriceFeed} from "./MockPriceOracle.sol";

/// @title FixedLending
/// @notice Fix for VulnerableLending: price collateral with an external, manipulation-resistant
///         oracle (Chainlink-style aggregate of off-chain markets) and validate every answer:
///         - answer must be positive and from a complete round,
///         - answer must be fresh (`updatedAt` within `maxStaleness`),
///         - answer must sit inside governance-set sanity bounds (circuit breaker).
///         Moving an AMM's reserves inside one transaction no longer changes the price used.
///         (A Uniswap-v2/v3 TWAP over a long enough window is the on-chain alternative.)
contract FixedLending {
    uint256 public constant LTV_BPS = 7_500;

    IERC20 public immutable collateral;
    IERC20 public immutable debtToken;
    IPriceFeed public immutable feed;
    uint256 public immutable maxStaleness;
    uint256 public immutable minPrice; // 1e18-scaled
    uint256 public immutable maxPrice; // 1e18-scaled

    mapping(address => uint256) public collateralOf;
    mapping(address => uint256) public debtOf;

    error ExceedsLtv();
    error TransferFailed();
    error InvalidPrice();
    error StalePrice();
    error PriceOutOfBounds();

    constructor(
        IERC20 collateral_,
        IERC20 debtToken_,
        IPriceFeed feed_,
        uint256 maxStaleness_,
        uint256 minPrice_,
        uint256 maxPrice_
    ) {
        collateral = collateral_;
        debtToken = debtToken_;
        feed = feed_;
        maxStaleness = maxStaleness_;
        minPrice = minPrice_;
        maxPrice = maxPrice_;
    }

    function deposit(uint256 amount) external {
        if (!collateral.transferFrom(msg.sender, address(this), amount)) revert TransferFailed();
        collateralOf[msg.sender] += amount;
    }

    /// @return price collateral price in debt-token units, scaled 1e18.
    function price() public view returns (uint256) {
        (uint80 roundId, int256 answer,, uint256 updatedAt, uint80 answeredInRound) = feed.latestRoundData();
        if (answer <= 0 || answeredInRound < roundId) revert InvalidPrice();
        if (block.timestamp - updatedAt > maxStaleness) revert StalePrice();

        uint256 scaled = uint256(answer) * 10 ** (18 - feed.decimals());
        if (scaled < minPrice || scaled > maxPrice) revert PriceOutOfBounds();
        return scaled;
    }

    function collateralValue(address user) public view returns (uint256) {
        return (collateralOf[user] * price()) / 1e18;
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
