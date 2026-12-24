// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Vm, VmSafe} from "forge-std/Vm.sol";
import {IVeriTixEvent} from "../../src/interfaces/IVeriTixEvent.sol";

/// @notice Test helper: lists a ticket as whoever owns it, so a resale can go through
library ListTicket {
    Vm private constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    function asOwner(IVeriTixEvent tickets, uint256 tokenId, uint256 price) internal {
        // Step out of a running startPrank and back into it afterwards
        (VmSafe.CallerMode mode, address caller, ) = vm.readCallers();
        bool pranking = mode == VmSafe.CallerMode.RecurrentPrank;
        if (pranking) vm.stopPrank();

        address holder = tickets.ownerOf(tokenId);
        vm.prank(holder);
        tickets.listTicket(tokenId, price);

        if (pranking) vm.startPrank(caller);
    }
}
