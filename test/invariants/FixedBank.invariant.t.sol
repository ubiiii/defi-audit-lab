// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {FixedBank} from "../../src/01-reentrancy/FixedBank.sol";

/// @notice Drives FixedBank with random deposits / withdrawals / transfers from a fixed actor set.
contract BankHandler is Test {
    FixedBank public bank;
    address[] public actors;

    constructor(FixedBank bank_) {
        bank = bank_;
        for (uint256 i; i < 4; ++i) {
            actors.push(makeAddr(string(abi.encodePacked("actor", vm.toString(i)))));
        }
    }

    function actorCount() external view returns (uint256) {
        return actors.length;
    }

    function deposit(uint256 actorSeed, uint256 amount) external {
        address actor = actors[actorSeed % actors.length];
        amount = bound(amount, 1, 100 ether);
        vm.deal(actor, amount);
        vm.prank(actor);
        bank.deposit{value: amount}();
    }

    function withdrawAll(uint256 actorSeed) external {
        address actor = actors[actorSeed % actors.length];
        if (bank.balances(actor) == 0) return;
        vm.prank(actor);
        bank.withdrawAll();
    }

    function transfer(uint256 fromSeed, uint256 toSeed, uint256 amount) external {
        address from = actors[fromSeed % actors.length];
        address to = actors[toSeed % actors.length];
        amount = bound(amount, 0, bank.balances(from));
        vm.prank(from);
        bank.transfer(to, amount);
    }
}

contract FixedBankInvariantTest is Test {
    FixedBank internal bank;
    BankHandler internal handler;

    function setUp() public {
        bank = new FixedBank();
        handler = new BankHandler(bank);
        targetContract(address(handler));
    }

    /// @dev Solvency: the ETH held always equals the sum of all ledger balances.
    function invariant_ethBalanceEqualsLedger() public view {
        uint256 sum;
        for (uint256 i; i < handler.actorCount(); ++i) {
            sum += bank.balances(handler.actors(i));
        }
        assertEq(address(bank).balance, sum);
    }
}
