# 07 - Rounding direction & divide-before-multiply (peg swap)

| | |
|---|---|
| **Severity** | Medium standalone (bounded per call); High when amplified |
| **Class** | Precision loss / rounding |
| **Vulnerable** | `src/07-rounding/VulnerablePegSwap.sol` |
| **Fixed** | `src/07-rounding/FixedPegSwap.sol` |
| **PoC** | `test/07-rounding/Rounding.t.sol` |

## Summary
A PSM-style 1:1 swap between a 6-decimal gem (USDC-like) and an 18-decimal stable (DAI-like);
`1 gem unit = 1e12 stable units`; 0.1% fee in gem.

## Root cause
1. **Rounding in the user's favour**: `buyStableExactOut` computes the gem the user must pay as
   `stableOut / 1e12` (floor). Any `stableOut < 1e12` costs **zero**.
2. **Divide before multiply**: fee = `gemIn / 10_000 * FEE_BPS` - truncates first, so trades below
   10,000 units pay no fee and every trade under-pays.

## Impact (from the PoCs)
- `test_exploit_exactOutRoundsDown_freeTokens`: attacker with zero gem extracts
  `1000 * (1e12 - 1)` stable units; protocol reserve value decreases.
- `test_exploit_divideBeforeMultiply_feeEvasion`: ~10 gem of volume in 1,000 slices pays zero fees.
Honest sizing: each call leaks less than one gem unit, so standalone impact is bounded by
`calls x unit value` (gas makes it unprofitable on L1, less so on cheap-gas chains / batched calls).
It becomes critical when the "unit" is valuable - e.g. a share whose exchange rate an attacker can inflate.

## Fix
Round every amount the user **pays** up (`ceilDiv`) and every amount the user **receives** down;
multiply before dividing; reject zero amounts. Fuzz tests check reserve value never decreases
for any exact-in / exact-out size; `test/invariants/FixedPegSwap.invariant.t.sol` checks it statefully.

## References
- Compound-v2-fork "empty market" exploits, e.g. Hundred Finance (April 2023): a manipulated
  exchange rate made redeem-side rounding lose large amounts.
- ERC-4626 rounding-direction requirements (EIP-4626).

## Detection
Slither **caught** divide-before-multiply (x2). It **missed** the rounding-direction bug,
which is the one that pays the attacker.

## Interview notes
- For every division ask "who benefits from the remainder?" - it must be the protocol.
- Normalise decimals explicitly; never assume 18.
