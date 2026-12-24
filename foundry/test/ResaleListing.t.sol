// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/VeriTixEvent.sol";
import "../src/interfaces/IVeriTixEvent.sol";

/// @notice A ticket can only be bought if its owner listed it, and only at the price they set
contract ResaleListingTest is Test {
    VeriTixEvent internal tickets;

    address internal organizer = makeAddr("organizer");
    address internal seller = makeAddr("seller");
    address internal buyer = makeAddr("buyer");

    uint256 internal constant PRICE = 0.1 ether;
    uint256 internal constant MAX_PRICE = 0.11 ether;
    uint256 internal constant TICKET = 1;

    function setUp() public {
        tickets = new VeriTixEvent("Concert", "CONC", 100, PRICE, organizer, "https://example.com/", 110, 5);
        vm.deal(seller, 1 ether);
        vm.deal(buyer, 1 ether);

        vm.prank(seller);
        tickets.mintTicket{value: PRICE}();
    }

    function _list(uint256 price) internal {
        vm.prank(seller);
        tickets.listTicket(TICKET, price);
    }

    // ============ THE BUG ============

    /// Before listings existed, anyone could take a ticket for 1 wei and refund it for the full price
    function testCannotTakeUnlistedTicketForOneWei() public {
        vm.prank(buyer);
        vm.expectRevert(IVeriTixEvent.TicketNotListed.selector);
        tickets.resaleTicket{value: 1}(TICKET, 1);

        assertEq(tickets.ownerOf(TICKET), seller);
        assertEq(address(tickets).balance, PRICE);
    }

    function testCannotTakeUnlistedTicketAtFullPrice() public {
        vm.prank(buyer);
        vm.expectRevert(IVeriTixEvent.TicketNotListed.selector);
        tickets.resaleTicket{value: PRICE}(TICKET, PRICE);
    }

    function testCannotPayLessThanListedPrice() public {
        _list(PRICE);

        vm.prank(buyer);
        vm.expectRevert(abi.encodeWithSelector(IVeriTixEvent.IncorrectPayment.selector, 1, PRICE));
        tickets.resaleTicket{value: 1}(TICKET, 1);

        assertEq(tickets.ownerOf(TICKET), seller);
    }

    // ============ LISTING ============

    function testSaleAtListedPrice() public {
        uint256 price = 0.105 ether;
        uint256 fee = (price * 5) / 100;
        uint256 sellerBefore = seller.balance;

        vm.expectEmit(true, true, false, true, address(tickets));
        emit IVeriTixEvent.TicketListed(TICKET, seller, price);
        _list(price);
        assertEq(tickets.listingPrice(TICKET), price);

        vm.prank(buyer);
        tickets.resaleTicket{value: price}(TICKET, price);

        assertEq(tickets.ownerOf(TICKET), buyer);
        assertEq(seller.balance, sellerBefore + price - fee);
        assertEq(organizer.balance, fee);
        assertEq(tickets.lastPricePaid(TICKET), price);
    }

    function testOnlyOwnerCanList() public {
        vm.prank(buyer);
        vm.expectRevert(IVeriTixEvent.NotTicketOwner.selector);
        tickets.listTicket(TICKET, PRICE);
    }

    function testCannotListMissingTicket() public {
        vm.prank(seller);
        vm.expectRevert(IVeriTixEvent.TicketNotFound.selector);
        tickets.listTicket(99, PRICE);
    }

    function testCannotListForNothing() public {
        vm.prank(seller);
        vm.expectRevert(IVeriTixEvent.InvalidResalePrice.selector);
        tickets.listTicket(TICKET, 0);
    }

    function testCannotListAboveCap() public {
        _list(MAX_PRICE);

        vm.prank(seller);
        vm.expectRevert(abi.encodeWithSelector(IVeriTixEvent.ExceedsResaleCap.selector, MAX_PRICE + 1, MAX_PRICE));
        tickets.listTicket(TICKET, MAX_PRICE + 1);
    }

    function testCannotListUsedTicket() public {
        vm.prank(organizer);
        tickets.checkIn(TICKET);

        vm.prank(seller);
        vm.expectRevert(IVeriTixEvent.TicketAlreadyUsed.selector);
        tickets.listTicket(TICKET, PRICE);
    }

    function testCannotListAfterCancellation() public {
        vm.prank(organizer);
        tickets.cancelEvent("Venue closed");

        vm.prank(seller);
        vm.expectRevert(IVeriTixEvent.EventIsCancelled.selector);
        tickets.listTicket(TICKET, PRICE);
    }

    function testOwnerCanChangePrice() public {
        _list(PRICE);
        _list(MAX_PRICE);

        // A buyer who saw the old price does not pay the new one by surprise
        vm.prank(buyer);
        vm.expectRevert(abi.encodeWithSelector(IVeriTixEvent.IncorrectPayment.selector, PRICE, MAX_PRICE));
        tickets.resaleTicket{value: PRICE}(TICKET, PRICE);
    }

    // ============ REMOVING A LISTING ============

    function testOwnerCanCancelListing() public {
        _list(PRICE);

        vm.prank(seller);
        tickets.cancelListing(TICKET);
        assertEq(tickets.listingPrice(TICKET), 0);

        vm.prank(buyer);
        vm.expectRevert(IVeriTixEvent.TicketNotListed.selector);
        tickets.resaleTicket{value: PRICE}(TICKET, PRICE);
    }

    function testOnlyOwnerCanCancelListing() public {
        _list(PRICE);

        vm.prank(buyer);
        vm.expectRevert(IVeriTixEvent.NotTicketOwner.selector);
        tickets.cancelListing(TICKET);
    }

    function testCannotCancelMissingListing() public {
        vm.prank(seller);
        vm.expectRevert(IVeriTixEvent.TicketNotListed.selector);
        tickets.cancelListing(TICKET);
    }

    /// The new owner has to list the ticket again before anyone can buy it from them
    function testSaleClearsListing() public {
        _list(PRICE);
        vm.prank(buyer);
        tickets.resaleTicket{value: PRICE}(TICKET, PRICE);
        assertEq(tickets.listingPrice(TICKET), 0);

        vm.prank(seller);
        vm.expectRevert(IVeriTixEvent.TicketNotListed.selector);
        tickets.resaleTicket{value: PRICE}(TICKET, PRICE);
    }

    function testRefundClearsListing() public {
        _list(PRICE);
        vm.prank(seller);
        tickets.refund(TICKET);
        assertEq(tickets.listingPrice(TICKET), 0);
    }

    function testCancelRefundClearsListing() public {
        _list(PRICE);
        vm.prank(organizer);
        tickets.cancelEvent("Venue closed");
        vm.prank(seller);
        tickets.cancelRefund(TICKET);
        assertEq(tickets.listingPrice(TICKET), 0);
    }

    function testCheckInClearsListing() public {
        _list(PRICE);
        vm.prank(organizer);
        tickets.checkIn(TICKET);
        assertEq(tickets.listingPrice(TICKET), 0);
    }

    // ============ ANY PRICE ============

    function testFuzz_OnlyListedPriceBuysTicket(uint256 listed, uint256 paid) public {
        listed = bound(listed, 1, MAX_PRICE);
        paid = bound(paid, 1, MAX_PRICE);
        _list(listed);

        vm.prank(buyer);
        if (paid != listed) {
            vm.expectRevert(abi.encodeWithSelector(IVeriTixEvent.IncorrectPayment.selector, paid, listed));
        }
        tickets.resaleTicket{value: paid}(TICKET, paid);

        assertEq(tickets.ownerOf(TICKET), paid == listed ? buyer : seller);
        assertEq(address(tickets).balance, PRICE);
    }
}
