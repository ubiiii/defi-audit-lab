// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @notice Minimal "SafeERC20": works with tokens that revert, return false, or return nothing
///         (e.g. USDT's non-standard `transfer`), and refuses to "succeed" against an address
///         with no code (a low-level call to an EOA always returns success=true).
library SafeTransferLib {
    error SafeTransferFailed();

    function safeTransfer(address token, address to, uint256 amount) internal {
        _call(token, abi.encodeWithSelector(0xa9059cbb, to, amount)); // transfer(address,uint256)
    }

    function safeTransferFrom(address token, address from, address to, uint256 amount) internal {
        _call(token, abi.encodeWithSelector(0x23b872dd, from, to, amount)); // transferFrom(address,address,uint256)
    }

    function _call(address token, bytes memory data) private {
        if (token.code.length == 0) revert SafeTransferFailed();
        (bool success, bytes memory ret) = token.call(data);
        if (!success || (ret.length != 0 && !abi.decode(ret, (bool)))) revert SafeTransferFailed();
    }
}
