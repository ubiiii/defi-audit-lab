# 08 - Uniswap-v4-style hook without pool-manager check

| | |
|---|---|
| **Severity** | High |
| **Class** | Access control on callbacks |
| **Vulnerable** | `src/08-hook-access-control/VulnerableRebateHook.sol` |
| **Fixed** | `src/08-hook-access-control/FixedRebateHook.sol` |
| **Mock** | `src/08-hook-access-control/MockPoolManager.sol` - a minimal self-written mock, **not** Uniswap code |
| **PoC** | `test/08-hook-access-control/HookAccessControl.t.sol` |

## Summary
In a v4-style design a singleton manager calls hook contracts (`beforeInitialize`, `afterSwap`, ...)
around pool actions. `VulnerableRebateHook` pays a 0.1% volume rebate from its token treasury in `afterSwap`.

## Root cause
1. Callbacks never check `msg.sender == poolManager`: anyone can call `afterSwap` with invented volume.
2. Pool creation is permissionless: anyone can create a pool of worthless tokens that names this
   hook and route real calls through the real manager.

## Impact (from the PoCs)
- `test_exploit_directHookCall_drainsRewards`: one direct call takes the entire 100k reward budget.
- `test_exploit_fakePool_farmsRewardsThroughManager`: even through the manager, a fake-token pool drains the budget.

## Fix
- `onlyPoolManager` on every callback.
- `beforeInitialize` only allows pools created by the hook owner and records them; `afterSwap` rejects unregistered pools.
- Remaining caveat (documented in code): the trader comes from user-supplied `hookData`; `sender`
  is the router, not the user. Rebates must cost more than they pay (fees), or identity must come from a trusted router.

## References
- Uniswap v4 hook design: the periphery `BaseHook` restricts callbacks with an `onlyPoolManager`
  modifier; pool initialization is permissionless. (Pattern described here; no Uniswap code is vendored.)

## Detection
Slither: **missed** (same findings on vulnerable and fixed hook).

## Interview notes
- Every external callback entry point (flash-loan `onFlashLoan`, `uniswapV3SwapCallback`, hooks)
  must authenticate its caller **and** validate the context (which pool/loan initiated it).
- `sender` in hook callbacks is usually a router; `tx.origin` is not an identity either.
