// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {MockERC20} from "../../src/common/MockERC20.sol";
import {FixedVault} from "../../src/04-vault-inflation/FixedVault.sol";

/// @notice Random deposits, redemptions and direct donations (the inflation-attack primitive).
contract VaultHandler is Test {
    FixedVault public vault;
    MockERC20 public token;
    address[] public actors;

    constructor(FixedVault vault_, MockERC20 token_) {
        vault = vault_;
        token = token_;
        for (uint256 i; i < 4; ++i) {
            address a = makeAddr(string(abi.encodePacked("vaultActor", vm.toString(i))));
            actors.push(a);
            vm.prank(a);
            token.approve(address(vault_), type(uint256).max);
        }
    }

    function actorCount() external view returns (uint256) {
        return actors.length;
    }

    function deposit(uint256 actorSeed, uint256 assets) external {
        address actor = actors[actorSeed % actors.length];
        assets = bound(assets, 1, 1e30);
        if (vault.convertToShares(assets) == 0) return; // would revert ZeroShares
        token.mint(actor, assets);
        vm.prank(actor);
        vault.deposit(assets, actor);
    }

    function redeem(uint256 actorSeed, uint256 shares) external {
        address actor = actors[actorSeed % actors.length];
        shares = bound(shares, 0, vault.balanceOf(actor));
        if (shares == 0 || vault.convertToAssets(shares) == 0) return;
        vm.prank(actor);
        vault.redeem(shares, actor);
    }

    function donate(uint256 amount) external {
        amount = bound(amount, 0, 1e30);
        token.mint(address(vault), amount);
    }
}

contract FixedVaultInvariantTest is Test {
    FixedVault internal vault;
    MockERC20 internal token;
    VaultHandler internal handler;

    function setUp() public {
        token = new MockERC20("Token", "TKN", 18);
        vault = new FixedVault(token);
        handler = new VaultHandler(vault, token);
        targetContract(address(handler));
    }

    /// @dev Solvency: redeeming every outstanding share never needs more assets than the vault holds.
    function invariant_vaultIsSolvent() public view {
        assertLe(vault.convertToAssets(vault.totalSupply()), vault.totalAssets());
    }

    /// @dev Share ledger consistency.
    function invariant_sharesSumToSupply() public view {
        uint256 sum;
        for (uint256 i; i < handler.actorCount(); ++i) {
            sum += vault.balanceOf(handler.actors(i));
        }
        assertEq(sum, vault.totalSupply());
    }
}
