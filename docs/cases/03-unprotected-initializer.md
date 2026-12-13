# 03 - Unprotected initializer (proxy)

| | |
|---|---|
| **Severity** | Critical |
| **Class** | Access control / initialization |
| **Vulnerable** | `src/03-unprotected-initializer/VulnerableWalletImpl.sol` (behind `SimpleProxy.sol`) |
| **Fixed** | `src/03-unprotected-initializer/FixedWalletImpl.sol` |
| **PoC** | `test/03-unprotected-initializer/UnprotectedInitializer.t.sol` |

## Summary
Behind a proxy, constructors don't run in the proxy's storage, so state is set by an
`initialize` function. `VulnerableWalletImpl.initialize(owner)` has no "already initialized"
flag and no access control.

## Root cause
Initialization is a privileged, one-time operation implemented as an ordinary public function.

## Impact (from the PoC)
- `test_exploit_reinitialize_takeOverWallet`: attacker calls `initialize(attacker)` through the
  live proxy, withdraws all 100 ETH, then `upgradeTo` attacker code - permanent takeover.
- `test_exploit_uninitializedImplementation_claimable`: the bare implementation is also claimable.
  With UUPS, an owned implementation can be dangerous if it can `delegatecall`/self-destruct.
- Also exploitable as a **front-run** when proxy deployment and initialization are separate transactions.

## Fix
- `initializer` guard: initialization succeeds once per storage context.
- Implementation constructor sets `initialized = true` (the `_disableInitializers()` pattern).
- Zero-address owner rejected; `upgradeTo` requires a contract.
- Deploy proxy and initialize **atomically** (init calldata in the proxy constructor).

## References
- Parity multisig wallet (July 2017): wallet initialization was reachable by anyone through the
  library delegatecall; attackers re-initialized wallets, became owners and drained them.
- Parity library (November 2017): the shared library contract was itself left uninitialized; a
  user claimed ownership and self-destructed it, freezing every wallet depending on it.

## Detection
Slither: **missed** (only `missing-zero-check` / `assembly` informational noise).

## Interview notes
- Check initializers on implementation **and** proxy; check every upgradeable parent's `__X_init`.
- Storage layout collisions across upgrades are the sibling bug class (use EIP-1967 slots / storage gaps / ERC-7201 namespaces).
