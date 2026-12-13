# defi-audit-lab

[![CI](https://github.com/ubiiii/defi-audit-lab/actions/workflows/ci.yml/badge.svg)](https://github.com/ubiiii/defi-audit-lab/actions/workflows/ci.yml)

A hands-on smart-contract security lab built with [Foundry](https://getfoundry.sh).
Each case is a small, readable, **deliberately vulnerable** contract modelled on a real,
publicly documented DeFi bug class, plus:

- a Foundry **exploit test** that proves impact (attacker balance goes up / an invariant breaks),
- the **fixed** contract and a test proving the same attack now fails,
- an audit-style **write-up** (severity, root cause, impact, PoC, fix, references) in [`docs/cases/`](docs/cases),
- **fuzz and invariant tests** on the fixed contracts,
- a real **Slither** run comparing what static analysis catches vs. misses.

Everything is self-contained Solidity `^0.8.24` (compiled with 0.8.28): no OpenZeppelin, no Uniswap
code, no RPC URLs, no forking. Tests run entirely offline.

> [!WARNING]
> **Intentionally vulnerable, educational code. Never deploy any contract from this repository.**
> Files named `Vulnerable*` / `PartiallyGuarded*` contain exploitable bugs on purpose, and are
> marked as such in their headers. Even the `Fixed*` contracts are minimal teaching examples,
> not audited production code.

## Cases

| # | Bug class | Real-world analogue | Severity | Exploit PoC (test) | Fix |
|---|---|---|---|---|---|
| 01 | [Reentrancy: classic, cross-function, read-only](docs/cases/01-reentrancy.md) | The DAO (2016); Curve-LP read-only reentrancy class (2022) | Critical / High | `test_exploit_classicReentrancy_drainsBank`, `test_exploit_crossFunction_beatsPartialGuard`, `test_exploit_readOnlyReentrancy_overBorrow` | CEI, one lock over all shared-state functions, views revert while locked |
| 02 | [Spot-price oracle manipulation (flash loan)](docs/cases/02-oracle-manipulation.md) | bZx (2020), Harvest Finance (2020) | Critical | `test_exploit_spotPriceManipulation_drainsLender` | External aggregated feed + staleness/round/bounds checks |
| 03 | [Unprotected initializer behind a proxy](docs/cases/03-unprotected-initializer.md) | Parity multisig (Jul + Nov 2017) | Critical | `test_exploit_reinitialize_takeOverWallet` | One-shot `initializer`, locked implementation, atomic init |
| 04 | [ERC-4626 first-depositor inflation](docs/cases/04-vault-inflation.md) | Class documented in EIP-4626 / OpenZeppelin ERC4626 docs | High | `test_exploit_firstDepositorInflation_stealsDeposit` | Virtual shares/assets offset, reject zero-share deposits |
| 05 | [Signature replay (nonce / chainId / domain / malleability)](docs/cases/05-signature-replay.md) | SWC-121, SWC-117 | High | `test_exploit_sameContractReplay_drainsSigner`, `test_exploit_crossDeploymentAndCrossChainReplay`, `test_exploit_signatureMalleability_acceptsTwin` | EIP-712 domain, nonces, deadline, low-s check |
| 06 | [Unchecked low-level call + fee-on-transfer accounting](docs/cases/06-unchecked-call-fot.md) | SWC-104; Balancer STA pools (2020) | Critical / High | `test_exploit_uncheckedCall_freeCredit`, `test_exploit_feeOnTransfer_insolvency` | Checked `SafeTransferLib`, balance-delta credit |
| 07 | [Rounding direction + divide-before-multiply](docs/cases/07-rounding.md) | Compound-fork empty-market rounding (e.g. Hundred Finance, 2023) | Medium (High if amplified) | `test_exploit_exactOutRoundsDown_freeTokens`, `test_exploit_divideBeforeMultiply_feeEvasion` | Round against the user (`ceilDiv` on inputs), multiply first |
| 08 | [Uniswap-v4-style hook without pool-manager check](docs/cases/08-hook-access-control.md) | v4 `BaseHook.onlyPoolManager` pattern (self-written mock, no Uniswap code) | High | `test_exploit_directHookCall_drainsRewards`, `test_exploit_fakePool_farmsRewardsThroughManager` | `onlyPoolManager`, owner-gated pool registration |

Every case also has `test_fix_*` tests that run the same attack against the fixed contract.

### Invariant / fuzz tests on fixed contracts

| Target | Property | File |
|---|---|---|
| `FixedBank` | ETH held == sum of ledger balances | `test/invariants/FixedBank.invariant.t.sol` |
| `FixedVault` | vault solvent (`convertToAssets(totalSupply) <= totalAssets`), shares sum to supply | `test/invariants/FixedVault.invariant.t.sol` |
| `FixedTokenVault` (5% fee token) | tokens held >= total credited; credits sum to total | `test/invariants/FixedTokenVault.invariant.t.sol` |
| `FixedPegSwap` | protocol reserve value never decreases through any swap | `test/invariants/FixedPegSwap.invariant.t.sol` |

Plus stateless fuzz tests: `testFuzz_fix_noFreeValueFromRoundTrip` (vault) and
`testFuzz_fix_exactIn/OutNeverLosesValue` (peg swap). Pointing the `FixedTokenVault` and
`FixedPegSwap` invariant suites at the vulnerable versions makes them fail immediately (checked locally),
which is a good exercise: copy the file and swap the contract name.

## Running it

```bash
# Install Foundry: https://book.getfoundry.sh/getting-started/installation
git clone --recurse-submodules https://github.com/ubiiii/defi-audit-lab
cd defi-audit-lab

forge build
forge test -vv                      # everything: PoCs, fixes, fuzz, invariants
forge fmt --check

# One case at a time
forge test --match-path 'test/02-oracle-manipulation/*' -vvv
# Just the exploits, or just the fixes
forge test --match-test 'test_exploit' -vv
forge test --match-test 'test_fix' -vv
# Watch an exploit's call trace (re-entrant calls, flash loan callback, ...)
forge test --match-test test_exploit_classicReentrancy_drainsBank -vvvv
# Invariants only
forge test --match-path 'test/invariants/*' -vv
```

Fuzz/invariant settings live in `foundry.toml` (`[fuzz] runs = 512`, `[invariant] runs = 128, depth = 64`).

## Slither comparison

A real run of Slither 0.11.6 on every contract (details and reproduction in
[`slither/README.md`](slither/README.md), condensed output in [`slither/findings.txt`](slither/findings.txt)):

| Intended bug | Caught by Slither? | Detector |
|---|---|---|
| 01 classic reentrancy | Yes | `reentrancy-eth` (High) |
| 01 cross-function reentrancy | Yes | `reentrancy-eth`, lists `transfer` as cross-function |
| 01 read-only reentrancy | Root cause only | `reentrancy-eth`, lists `getPrice()`; cannot see the external lender |
| 02 spot-price oracle | **No** | - |
| 03 unprotected initializer | **No** | - |
| 04 ERC-4626 inflation | **No** | identical output for vulnerable and fixed vault |
| 05 signature replay | **No** | - |
| 06 unchecked low-level call | Yes | `unchecked-lowlevel` (Medium) |
| 06 fee-on-transfer accounting | **No** | (and a High false positive on the fix) |
| 07 divide-before-multiply | Yes | `divide-before-multiply` (Medium) |
| 07 rounding direction | **No** | - |
| 08 hook caller check | **No** | identical output for vulnerable and fixed hook |

**5 / 12 caught.** Static analysis reliably finds *code patterns*; the economic and logic bugs
that cause most large DeFi losses need invariants, PoCs and a human threat model.

## Layout

```
src/
  common/                 shared mocks: ERC-20s (standard, fee-on-transfer, return-false),
                          flash lender, reentrancy guard, SafeTransferLib
  01-reentrancy/ ... 08-hook-access-control/   Vulnerable*.sol, Fixed*.sol, supporting contracts
test/
  01-.../ ... 08-.../     exploit + fix tests per case
  invariants/             handler-based invariant suites
docs/
  cases/                  audit-style write-ups
  audit-checklist.md      review checklist
slither/                  run script, summarizer, findings, comparison
```

## Audit checklist

[`docs/audit-checklist.md`](docs/audit-checklist.md) - a top-down review checklist (access control,
external calls, token integration, oracles, math, signatures, economics, how to prove a finding).

## Disclaimer

This repository is for education and interview preparation. The vulnerable contracts are
intentionally insecure; the fixed contracts are simplified and unaudited. Do not deploy any of
this code or use it to attack systems you do not own. Incident references are to public post-mortems
and are summarised at the level of the bug class; numbers in the PoCs are illustrative.

## License

[MIT](LICENSE) (c) ubiiii
