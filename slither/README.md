# Slither: what a static analyser catches (and misses) in this lab

**Setup (real run, not hypothetical):** Slither `0.11.6`, solc `0.8.28` via `solc-select`,
default detector set, each file analysed on its own with the `solc` framework.
Reproduce with:

```bash
python3 -m venv .venv && .venv/bin/pip install slither-analyzer solc-select
.venv/bin/solc-select install 0.8.28 && .venv/bin/solc-select use 0.8.28
PATH="$PWD/.venv/bin:$HOME/.foundry/bin:$PATH" ./slither/run-slither.sh
```

Raw per-file output is condensed into [`findings.txt`](findings.txt) (impact, detector, count).
The JSON reports are written to `slither/raw/` (git-ignored: they embed absolute local paths).

## Did Slither flag the *intended* bug?

| # | Intended bug | Vulnerable file | Slither on vulnerable | Slither on fixed | Verdict |
|---|---|---|---|---|---|
| 1a | Classic reentrancy | `VulnerableBank` | **High `reentrancy-eth`** (state written after `call`) | not reported on `FixedBank` | **Caught** |
| 1b | Cross-function reentrancy past a partial `nonReentrant` | `PartiallyGuardedBank` | **High `reentrancy-eth`**, explicitly lists `transfer(address,uint256)` as a cross-function entry point | not reported | **Caught** |
| 1c | Read-only reentrancy (third-party lender reads `getPrice()` mid-update) | `VulnerableLPPool` | **High `reentrancy-eth`**, lists `getPrice()` as reading `totalEth` | not reported on `FixedLPPool` | **Caught (root cause)** - it flags the stale state + view; it cannot reason about the *external* lender that trusts that view |
| 2 | Spot-price oracle manipulation | `VulnerableLending` | only Low `reentrancy-benign` | `FixedLending`: Medium `unused-return` (ignored `startedAt`), Low `timestamp` | **Missed** - economic/design bug, nothing syntactically wrong |
| 3 | Unprotected / re-callable initializer | `VulnerableWalletImpl` | only Low `missing-zero-check`, Info `assembly` | similar noise | **Missed** - no `unprotected-upgrade` hit for this hand-rolled UUPS pattern |
| 4 | ERC-4626 first-depositor inflation | `VulnerableVault` | Medium `incorrect-equality`, Medium `reentrancy-no-eth`, Low `reentrancy-benign` | **identical findings** on `FixedVault` | **Missed** - same output for broken and fixed vault |
| 5 | Signature replay (no nonce / chainId / domain) | `VulnerableSigVault` | only Low `reentrancy-benign` | `FixedSigVault`: Low `timestamp`, Info naming | **Missed** |
| 6a | Unchecked low-level call return | `VulnerableTokenVault` | **Medium `unchecked-lowlevel`** | not reported on `FixedTokenVault` | **Caught** (solc also warns: "Return value of low-level calls not used") |
| 6b | Fee-on-transfer accounting mismatch | `VulnerableTokenVault` | nothing specific | `FixedTokenVault`: High `reentrancy-balance` on the balance-delta pattern | **Missed** - and the *fix* draws a High (see false positives) |
| 7a | Divide-before-multiply fee precision loss | `VulnerablePegSwap` | **Medium `divide-before-multiply` x2** | `FixedPegSwap`: no findings | **Caught** |
| 7b | Rounding direction favours the user (exact-out input floored) | `VulnerablePegSwap` | nothing specific | no findings | **Missed** - only the divide-before-multiply half is visible |
| 8 | Hook callable by anyone / attachable to any pool | `VulnerableRebateHook` | High `reentrancy-balance`, Low `missing-zero-check` (unrelated) | `FixedRebateHook`: same two detectors | **Missed** - same findings for broken and fixed hook |

**Score: 5 of 12 intended bugs flagged (1a, 1b, 1c, 6a, 7a), 7 missed.** Every miss is a
business-logic / economic / cryptographic-protocol bug (price source, initialisation
semantics, share math, replay domain, token-behaviour assumptions, rounding direction, caller
authentication in a callback). Every hit is a local code pattern (state after external call,
ignored return value, division order).

## False positives / noise worth being able to explain

- `erc20-interface` (Medium) on the banks: they have a `transfer(address,uint256)` that is not an ERC-20 transfer.
- `reentrancy-balance` (High) on `FixedTokenVault.deposit`: balance-delta accounting *is* the fix; it is protected by `nonReentrant`, which this detector does not take into account.
- `reentrancy-balance` (High) on both hooks: `balanceOf` read then `transfer` of the same token we hold; no re-entrant path changes the outcome.
- `reentrancy-no-eth` / `incorrect-equality` on `FixedVault`: `nonReentrant` is present; `== 0` checks are deliberate zero-amount guards.
- `unused-return` on `FixedLending`: `startedAt` from `latestRoundData` is intentionally ignored.
- `timestamp` on staleness / deadline checks: using `block.timestamp` at minute/hour granularity is the intended design.

**Takeaway for an audit:** run Slither first as a cheap triage pass that reliably finds
pattern bugs, then spend the human time on invariants, economic attacks and trust assumptions,
which is where 7 of 12 bugs here (and most high-value DeFi losses) live.
