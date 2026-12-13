# 05 - Signature replay (missing nonce / chainId / domain)

| | |
|---|---|
| **Severity** | High |
| **Class** | Signature verification - SWC-121 (replay), SWC-117 (malleability) |
| **Vulnerable** | `src/05-signature-replay/VulnerableSigVault.sol` |
| **Fixed** | `src/05-signature-replay/FixedSigVault.sol` |
| **PoC** | `test/05-signature-replay/SignatureReplay.t.sol` |

## Summary
Gasless withdrawals: the owner signs `keccak256(owner, to, amount)` and a relayer submits it.
The signed message does not say **how many times**, **on which chain**, **for which contract**,
or **until when**.

## Impact (from the PoCs)
- `test_exploit_sameContractReplay_drainsSigner`: one signed 100-token payment is submitted 10
  times; the recipient takes all 1,000.
- `test_exploit_crossDeploymentAndCrossChainReplay`: the same signature works on a second
  deployment and after a chain-id change.
- `test_exploit_signatureMalleability_acceptsTwin`: `(r, n - s, v ^ 1)` also verifies - any
  "used signatures" set keyed by signature bytes would be bypassed.

## Fix
EIP-712 typed data: `Withdraw(owner,to,amount,nonce,deadline)` under a domain separator of
`(name, version, chainId, verifyingContract)`, recomputed if `block.chainid` changes;
per-owner nonces consumed on use; deadline; reject `s > n/2`, bad `v`, and `address(0)` signer.
Tests: replay, cross-deployment, cross-chain, malleable and expired signatures all revert.

## References
- EIP-712 (typed structured data signing), EIP-2612 (`permit` with nonces + deadline), EIP-155 (chain id in transactions).
- SWC-121 and SWC-117 in the SWC registry.
- Related real-world class: the June 2022 Optimism/Wintermute incident involved replaying a
  contract-deployment transaction across chains.

## Detection
Slither: **missed**.

## Interview notes
- Nonce in the struct **and** consumed; domain bound to chain **and** contract; deadline.
- Use a vetted ECDSA library (OpenZeppelin `ECDSA`/`SignatureChecker`), and support ERC-1271 for contract wallets.
- Track nonces per signer, not per signature hash.
