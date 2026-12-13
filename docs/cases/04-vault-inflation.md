# 04 - ERC-4626 first-depositor (share inflation) attack

| | |
|---|---|
| **Severity** | High |
| **Class** | Share accounting / rounding |
| **Vulnerable** | `src/04-vault-inflation/VulnerableVault.sol` |
| **Fixed** | `src/04-vault-inflation/FixedVault.sol` |
| **PoC** | `test/04-vault-inflation/VaultInflation.t.sol` |

## Summary
`shares = assets * totalSupply / totalAssets`, with `totalAssets = asset.balanceOf(vault)`.
On an empty vault the attacker controls both sides of that fraction.

## Root cause
1. `totalAssets` can be raised by a direct transfer ("donation") that mints no shares.
2. Integer division rounds a victim's shares down - to zero if the donation is large enough.
3. Zero-share deposits are accepted.

## Impact (from the PoC)
`test_exploit_firstDepositorInflation_stealsDeposit` (attacker front-runs a 10,000-token deposit):
1. Deposit 1 wei -> 1 share.  2. Donate 10,000 tokens -> 1 share is worth ~10,000 tokens.
3. Victim deposits 10,000 tokens -> `10_000e18 * 1 / (10_000e18 + 1) = 0` shares.
4. Attacker redeems 1 share for 20,000 tokens. **Victim loses 100%.**

## Fix
OpenZeppelin-style **virtual shares and assets** (`DECIMALS_OFFSET = 6`):
`shares = assets * (supply + 10**6) / (totalAssets + 1)`. The donation is shared with 1e6
virtual shares the attacker doesn't own, so the attack costs more than it gains; and deposits
that would mint 0 shares revert. In `test_fix_virtualShares_attackUnprofitable` the attacker
loses ~half its donation and the victim loses < 0.0001%. Other mitigations: dead shares minted
at deployment, internal asset accounting, a seeded first deposit, `minSharesOut` slippage checks.
Fuzz: `testFuzz_fix_noFreeValueFromRoundTrip`. Invariants: `test/invariants/FixedVault.invariant.t.sol`.

## References
- ERC-4626 specification (EIP-4626), "Security Considerations" on rounding and inflation.
- OpenZeppelin Contracts ERC4626 documentation describing the inflation attack and the virtual-offset defence (introduced in v4.9).

## Detection
Slither: **missed** - identical findings for vulnerable and fixed vault.

## Interview notes
- ERC-4626 rounding rule: round **against** the user (deposit/redeem down, mint/withdraw up).
- Same shape appears in Compound-v2-fork "empty market" bugs (exchange rate inflated on an empty cToken).
