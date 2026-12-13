# Smart-contract audit checklist

A working checklist distilled from the cases in this lab plus common review practice.
Use it top-down: understand the system, then hunt by bug class, then prove findings with tests.

## 0. Before reading code
- [ ] What is the system supposed to do? Write down the **invariants** in plain English
      (e.g. "sum of user balances <= tokens held", "share price never decreases except via losses").
- [ ] Who are the actors and what is each trusted to do (users, keepers, admins, oracles, bridges, routers)?
- [ ] What external contracts/tokens are integrated, and which behaviours are assumed?
- [ ] Which chain(s)? (L2 sequencer, block time, `block.number` semantics, precompiles, `PUSH0`, gas costs.)
- [ ] Upgradeability, admin keys, timelocks, pause switches - who can change what, how fast?

## 1. Access control & initialization  (case 03, 08)
- [ ] Every state-changing `external`/`public` function: who may call it? Is that enforced?
- [ ] Initializers: one-shot guard, called atomically with deployment, implementation locked (`_disableInitializers`).
- [ ] Upgrade functions gated; storage layout compatible across versions (EIP-1967 / ERC-7201 / gaps).
- [ ] Callbacks (`onFlashLoan`, swap callbacks, hooks, `onERC721Received`) authenticate `msg.sender` **and** validate context.
- [ ] No `tx.origin` authentication; router `sender` parameters are not end-user identity.
- [ ] Two-step ownership transfer; zero-address checks; role admin hierarchy sane.

## 2. External calls & reentrancy  (case 01)
- [ ] Checks-Effects-Interactions everywhere value or control leaves the contract.
- [ ] Reentrancy lock covers **all** functions sharing the state, not just the obvious one.
- [ ] Views used by other protocols (prices, rates) are not readable mid-update (read-only reentrancy).
- [ ] Token hooks considered: ERC-777, ERC-721/1155 receivers, native ETH `receive`.
- [ ] Low-level `call` return values checked; calls to addresses without code handled (case 06).
- [ ] Unbounded loops over external calls / user-growable arrays (DoS); push vs pull payments.

## 3. Token integration  (case 06)
- [ ] Use SafeERC20-style wrappers (no-return tokens like USDT, return-false tokens).
- [ ] Fee-on-transfer / rebasing tokens: balance-delta accounting, or explicitly unsupported (allowlist).
- [ ] Decimals read and normalised, not assumed 18 (case 07).
- [ ] Approval race / infinite approvals; `permit` front-running griefing (use try/catch around `permit`).
- [ ] Blocklistable / pausable tokens can freeze flows - is there an escape hatch?

## 4. Oracles & pricing  (case 02)
- [ ] Can the price be moved within one transaction (spot reserves, `balanceOf`-derived rates)? Then it is attacker-controlled.
- [ ] External feeds: positive answer, staleness (`updatedAt`), round completeness, decimals, L2 sequencer-uptime feed, min/max bounds.
- [ ] TWAP window length vs. pool liquidity (cost to move it for N blocks).
- [ ] What happens if the oracle reverts or freezes (liquidations stuck? withdrawals blocked?).

## 5. Math, rounding & share accounting  (case 04, 07)
- [ ] Every division: who gets the remainder? Must be the protocol (round against the user).
- [ ] Multiply before divide; watch for overflow in the product (use `mulDiv`).
- [ ] Share/asset conversions safe on an **empty** pool/vault (first-depositor inflation; virtual shares / dead shares).
- [ ] Donations via direct transfer cannot skew accounting (`balanceOf` vs internal accounting).
- [ ] Zero-amount edge cases: 0 shares minted, 0 assets returned, 0 fee charged.
- [ ] `unchecked` blocks and casts (`int256 <-> uint256`, downcasts) justified.

## 6. Signatures & replay  (case 05)
- [ ] EIP-712 domain includes `chainId` and `verifyingContract`; rebuilt on chain fork.
- [ ] Nonce in the signed struct and consumed; deadline enforced.
- [ ] `ecrecover` returning `address(0)` rejected; low-s enforced (or OZ `ECDSA`); ERC-1271 for contract signers.
- [ ] Signed payload covers **every** parameter that matters (recipient, token, amount, fee, calldata).
- [ ] Cross-chain messages: replay protection per source chain + message id.

## 7. DeFi economics & MEV
- [ ] Flash-loan-funded version of every attack considered (capital is free for one transaction).
- [ ] Slippage / `minOut` / deadline parameters on user-facing swaps and deposits.
- [ ] Sandwichable operations (rebalances, harvests, liquidations) - who can front-run whom?
- [ ] Liquidation incentives positive in stress; bad-debt handling; dust positions.
- [ ] Governance: flash-loanable voting power, proposal timelocks.

## 8. Proving it (what reviewers expect from a finding)
- [ ] Foundry PoC: attacker starts with X, ends with Y > X, or an invariant is shown broken.
- [ ] Severity = impact x likelihood, stated with assumptions.
- [ ] Root cause in one sentence; minimal fix; test that the fix holds (and the PoC now fails).
- [ ] Fuzz / invariant tests for the property the fix restores.
- [ ] Run static analysis (Slither, `forge lint`, Aderyn) as triage, not as proof - see `slither/README.md`:
      pattern bugs are caught, economic and logic bugs mostly are not.

## Severity rubric used in this lab
| Severity | Meaning |
|---|---|
| Critical | Direct theft or permanent loss of user/protocol funds, permissionless, no special conditions |
| High | Theft/loss under realistic conditions (front-running, specific integration) or protocol insolvency |
| Medium | Bounded loss, griefing, value leak, or requires unlikely conditions |
| Low | Best-practice deviation with little direct impact |
