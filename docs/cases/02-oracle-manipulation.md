# 02 - Spot-price oracle manipulation (flash loan)

| | |
|---|---|
| **Severity** | Critical |
| **Class** | Price oracle manipulation |
| **Vulnerable** | `src/02-oracle-manipulation/VulnerableLending.sol` (+ `SimpleAMM.sol`) |
| **Fixed** | `src/02-oracle-manipulation/FixedLending.sol` (+ `MockPriceOracle.sol`) |
| **PoC** | `test/02-oracle-manipulation/OracleManipulation.t.sol` |

## Summary
A lender values collateral with `amm.spotPrice() = reserve1 / reserve0` of a constant-product
pool. Reserves can be moved arbitrarily inside one transaction by anyone with capital, and
flash loans make that capital free.

## Root cause
Spot reserves are *state the attacker controls for the duration of a transaction*. Using them
as a price means the attacker chooses the price.

## Impact (from the PoC)
`test_exploit_spotPriceManipulation_drainsLender`, all in one transaction, starting with zero capital:
1. Flash-borrow 9M USD.
2. Swap it into the 1,000 COL / 1M USD pool: receive ~900 COL; COL spot price rises ~100x.
3. Deposit the ~900 COL; at the manipulated price it "is worth" ~90M; borrow the lender's whole 20M.
4. Repay 9M. **Profit: 11M USD.** The lender holds ~900 COL (~0.9M at the true price) against 20M debt.

## Fix
`FixedLending` reads a Chainlink-style aggregated feed (`IPriceFeed.latestRoundData`) and validates it:
- `answer > 0` and `answeredInRound >= roundId`,
- freshness: `block.timestamp - updatedAt <= maxStaleness`,
- sanity bounds `minPrice <= price <= maxPrice` (circuit breaker against a broken/compromised feed).
Tests: the same attack now cannot repay the flash loan and reverts (`NotRepaid`); AMM spot moves
~100x while the lender's price does not move; stale, zero and out-of-bounds answers revert.
On-chain alternative: a TWAP (Uniswap v2 cumulative prices / v3 `observe`) over a window long
enough that moving it costs more than the attack gains, ideally combined with a deviation check.

## References
- bZx (February 2020): flash-loan attacks that manipulated DEX spot prices the protocol relied on.
- Harvest Finance (October 2020): vault share pricing manipulated via Curve pool balances in-transaction.

## Detection
Slither: **missed** (only Low `reentrancy-benign`). This is a design bug; nothing is syntactically wrong.

## Interview notes
- Ask of every price: "can someone move this within one transaction? how much does it cost?"
- TWAPs trade manipulation resistance for latency; low-liquidity pools are cheap to move even over a window.
- External feeds add trust and liveness assumptions: handle staleness, L2 sequencer downtime, decimals.
