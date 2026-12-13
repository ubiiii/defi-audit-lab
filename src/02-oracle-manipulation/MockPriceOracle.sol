// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @notice Chainlink-AggregatorV3-shaped interface (only what the lab needs).
interface IPriceFeed {
    function decimals() external view returns (uint8);
    function latestRoundData()
        external
        view
        returns (uint80 roundId, int256 answer, uint256 startedAt, uint256 updatedAt, uint80 answeredInRound);
}

/// @notice Test double for an off-chain-aggregated price feed. In production this would be
///         a decentralised oracle network feed, NOT something a single EOA can set.
contract MockPriceOracle is IPriceFeed {
    uint8 public constant decimals = 8;
    int256 public answer;
    uint256 public updatedAt;
    uint80 public roundId;

    function setPrice(int256 answer_) external {
        answer = answer_;
        updatedAt = block.timestamp;
        roundId++;
    }

    function latestRoundData() external view returns (uint80, int256, uint256, uint256, uint80) {
        return (roundId, answer, updatedAt, updatedAt, roundId);
    }
}
