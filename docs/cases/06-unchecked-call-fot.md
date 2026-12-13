# 06 - Unchecked low-level call return & fee-on-transfer accounting

| | |
|---|---|
| **Severity** | Critical (unchecked call: free credit) / High (fee-on-transfer: insolvency) |
| **Class** | Unchecked return value - SWC-104; token-integration assumptions |
| **Vulnerable** | `src/06-unchecked-call-fot/VulnerableTokenVault.sol` |
| **Fixed** | `src/06-unchecked-call-fot/FixedTokenVault.sol`, `src/common/SafeTransferLib.sol` |
| **PoC** | `test/06-unchecked-call-fot/UncheckedCallFoT.t.sol` |

## Root cause
1. `address(token).call(transferFrom...)` - a low-level call **never reverts**; it returns
   `success=false`, which is ignored. Tokens that return `false` instead of reverting are also accepted.
2. The vault credits the **requested** `amount`, but a fee-on-transfer token delivers `amount - fee`.

## Impact (from the PoCs)
- `test_exploit_uncheckedCall_freeCredit`: attacker with 0 tokens and no approval is credited
  1,000 and withdraws the victim's 1,000.
- `test_exploit_uncheckedCall_returnFalseToken`: same with a return-`false` token.
- `test_exploit_feeOnTransfer_insolvency`: with a 10% fee token the vault holds 1,800 but owes
  2,000; the first withdrawer is paid in full and the last cannot exit.

## Fix
- `SafeTransferLib`: require `success`, and `returndata` empty or `true`, and `token.code.length > 0`
  (a call to an address without code "succeeds").
- Credit `balanceAfter - balanceBefore`; `nonReentrant` because hook-bearing tokens could re-enter between the reads.
Tests: failed / false / no-code transfers revert; with a fee token credits equal holdings and
everyone exits. Invariant: `test/invariants/FixedTokenVault.invariant.t.sol` (holdings >= credits).

## References
- SWC-104 (Unchecked Call Return Value).
- Balancer (June 2020): pools holding the deflationary STA token were drained because pool
  accounting assumed the transferred amount was received.

## Detection
Slither **caught** the unchecked call (`unchecked-lowlevel`, Medium; solc also warns). It
**missed** the fee-on-transfer mismatch and reports a High `reentrancy-balance` false positive on the fix.

## Interview notes
- Enumerate weird-ERC20 behaviours: no return value (USDT), return false, fee-on-transfer, rebasing,
  blocklists, pausable, upgradeable, hooks (ERC-777), multiple addresses, low/high decimals.
- Decide: support them correctly, or explicitly allowlist tokens and document it.
