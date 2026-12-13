# 01 - Reentrancy (classic, cross-function, read-only)

| | |
|---|---|
| **Severity** | Critical (classic, cross-function) / High (read-only: loss is in an integrating protocol) |
| **Class** | Reentrancy - SWC-107 |
| **Vulnerable** | `src/01-reentrancy/VulnerableBank.sol`, `PartiallyGuardedBank.sol`, `VulnerableLPPool.sol` |
| **Fixed** | `src/01-reentrancy/FixedBank.sol`, `FixedLPPool.sol` |
| **PoC** | `test/01-reentrancy/Reentrancy.t.sol`, `test/01-reentrancy/ReadOnlyReentrancy.t.sol` |

## Summary
Three contracts hand control to an untrusted address (an ETH `call`) while their own state
is half-updated. The attacker's `receive()` runs in that window.

## Root cause
- **Classic** (`VulnerableBank.withdrawAll`): balance is zeroed *after* the ETH transfer, so a
  re-entrant `withdrawAll` sees the old balance and pays again.
- **Cross-function** (`PartiallyGuardedBank`): `withdrawAll` got `nonReentrant`, but `transfer`
  shares the same `balances` mapping and is unguarded. The attacker re-enters `transfer` to
  move the not-yet-debited balance to an accomplice.
- **Read-only** (`VulnerableLPPool.removeLiquidity`): shares are burned, ETH is sent, and only
  then is `totalEth` reduced. During the callback `getPrice() = totalEth / totalSupply` is
  inflated. The pool's own funds are safe (its mutating functions are locked), but
  `LPCollateralLender`, which prices collateral with `getPrice()`, lends against that number.

## Impact (from the PoCs)
- `test_exploit_classicReentrancy_drainsBank`: 1 ETH deposit drains a 21 ETH bank.
- `test_exploit_crossFunction_beatsPartialGuard`: 5 ETH deposit is withdrawn *and* transferred;
  10 ETH out, bank insolvent.
- `test_exploit_readOnlyReentrancy_overBorrow`: price read inside the callback is ~9.09x the
  real price; the attacker borrows ~727 against 100 ETH of collateral, leaves >7x bad debt.

## Fix
1. **Checks-Effects-Interactions**: finish every state write before any external call.
2. **One lock for every function that touches the shared state** (not just the obvious one).
3. **Guard views** that integrators use for pricing: `FixedLPPool.getPrice()` reverts while the
   lock is held, so no external protocol can read a mid-operation value.
Tests: `test_fix_*` in both files show the same attacks revert, honest flows still work, and
`test/invariants/FixedBank.invariant.t.sol` checks `address(bank).balance == sum(balances)`.

## References
- The DAO (June 2016): recursive withdrawal reentrancy that led to the Ethereum/Ethereum Classic split.
- SWC-107 (Reentrancy) in the SWC registry.
- The read-only reentrancy class was widely discussed in 2022 for protocols that priced Curve
  LP tokens from pool views during `remove_liquidity` callbacks; this case reproduces the pattern generically.

## Detection
Slither `reentrancy-eth` (High) flags all three vulnerable contracts and even lists `transfer`
and `getPrice` as cross-function readers. It cannot see that an *external* lender trusts the view.

## Interview notes
- `nonReentrant` protects functions, not state. Ask "what else reads this state?"
- `transfer`/`send`'s 2300-gas stipend is not a reentrancy defence (gas costs change; EIP-1884).
- ERC-777 / ERC-721 `onERC721Received` / ERC-1155 hooks are reentrancy vectors without ETH.
