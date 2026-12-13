// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC20} from "../common/IERC20.sol";

/// @title FixedSigVault
/// @notice Fix for VulnerableSigVault using EIP-712 typed data:
///         - Domain separator binds signatures to (name, version, chainId, this contract).
///           It is recomputed if block.chainid changes (chain fork protection).
///         - Per-owner `nonces` make every signature single-use and ordered.
///         - `deadline` bounds the signature's lifetime.
///         - Signature checks reject high-s (malleable) signatures, bad `v`, and address(0).
contract FixedSigVault {
    bytes32 public constant WITHDRAW_TYPEHASH =
        keccak256("Withdraw(address owner,address to,uint256 amount,uint256 nonce,uint256 deadline)");
    bytes32 private constant DOMAIN_TYPEHASH =
        keccak256("EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)");
    /// @dev secp256k1n / 2 - signatures with s above this are the malleable twin of a valid one.
    uint256 private constant HALF_N = 0x7FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF5D576E7357A4501DDFE92F46681B20A0;

    IERC20 public immutable token;
    uint256 private immutable _cachedChainId;
    bytes32 private immutable _cachedDomainSeparator;

    mapping(address => uint256) public balanceOf;
    mapping(address => uint256) public nonces;

    error BadSignature();
    error Expired();
    error TransferFailed();

    constructor(IERC20 token_) {
        token = token_;
        _cachedChainId = block.chainid;
        _cachedDomainSeparator = _buildDomainSeparator();
    }

    function DOMAIN_SEPARATOR() public view returns (bytes32) {
        return block.chainid == _cachedChainId ? _cachedDomainSeparator : _buildDomainSeparator();
    }

    function deposit(uint256 amount) external {
        if (!token.transferFrom(msg.sender, address(this), amount)) revert TransferFailed();
        balanceOf[msg.sender] += amount;
    }

    function withdrawWithSig(
        address owner,
        address to,
        uint256 amount,
        uint256 deadline,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) external {
        if (block.timestamp > deadline) revert Expired();

        // Consume the nonce as part of building the digest: a replay uses a stale nonce.
        bytes32 structHash = keccak256(abi.encode(WITHDRAW_TYPEHASH, owner, to, amount, nonces[owner]++, deadline));
        bytes32 digest = keccak256(abi.encodePacked("\x19\x01", DOMAIN_SEPARATOR(), structHash));
        if (_recover(digest, v, r, s) != owner) revert BadSignature();

        balanceOf[owner] -= amount;
        if (!token.transfer(to, amount)) revert TransferFailed();
    }

    function _recover(bytes32 digest, uint8 v, bytes32 r, bytes32 s) private pure returns (address signer) {
        if (uint256(s) > HALF_N || (v != 27 && v != 28)) revert BadSignature();
        signer = ecrecover(digest, v, r, s);
        if (signer == address(0)) revert BadSignature();
    }

    function _buildDomainSeparator() private view returns (bytes32) {
        return keccak256(
            abi.encode(
                DOMAIN_TYPEHASH, keccak256("FixedSigVault"), keccak256("1"), block.chainid, address(this)
            )
        );
    }
}
