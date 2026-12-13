// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {FeeOnTransferToken} from "../../src/common/FeeOnTransferToken.sol";
import {FixedTokenVault} from "../../src/06-unchecked-call-fot/FixedTokenVault.sol";

/// @notice Random deposits/withdrawals of a 5% fee-on-transfer token, including deposits
///         from actors with insufficient balance (which must revert, never credit).
contract TokenVaultHandler is Test {
    FixedTokenVault public vault;
    FeeOnTransferToken public token;
    address[] public actors;

    constructor(FixedTokenVault vault_, FeeOnTransferToken token_) {
        vault = vault_;
        token = token_;
        for (uint256 i; i < 4; ++i) {
            address a = makeAddr(string(abi.encodePacked("tvActor", vm.toString(i))));
            actors.push(a);
            vm.prank(a);
            token.approve(address(vault_), type(uint256).max);
        }
    }

    function actorCount() external view returns (uint256) {
        return actors.length;
    }

    function deposit(uint256 actorSeed, uint256 mintAmount, uint256 depositAmount) external {
        address actor = actors[actorSeed % actors.length];
        token.mint(actor, bound(mintAmount, 0, 1e27));
        depositAmount = bound(depositAmount, 0, 2e27); // may exceed balance on purpose
        vm.prank(actor);
        try vault.deposit(depositAmount) {} catch {}
    }

    function withdraw(uint256 actorSeed, uint256 amount) external {
        address actor = actors[actorSeed % actors.length];
        amount = bound(amount, 0, vault.balanceOf(actor));
        vm.prank(actor);
        vault.withdraw(amount);
    }
}

contract FixedTokenVaultInvariantTest is Test {
    FixedTokenVault internal vault;
    FeeOnTransferToken internal token;
    TokenVaultHandler internal handler;

    function setUp() public {
        token = new FeeOnTransferToken(500);
        vault = new FixedTokenVault(token);
        handler = new TokenVaultHandler(vault, token);
        targetContract(address(handler));
    }

    /// @dev Solvency: tokens held always cover every credited balance (exactly, here).
    function invariant_holdingsCoverCredits() public view {
        assertGe(token.balanceOf(address(vault)), vault.totalCredited());
    }

    function invariant_creditsSumToTotal() public view {
        uint256 sum;
        for (uint256 i; i < handler.actorCount(); ++i) {
            sum += vault.balanceOf(handler.actors(i));
        }
        assertEq(sum, vault.totalCredited());
    }
}
