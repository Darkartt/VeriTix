# VeriTix

Event ticketing contracts in Solidity. Each event gets its own ERC-721 contract, and each ticket is a token in it.

**Status:** prototype. The contracts have not had an independent audit, so don't use them with real funds.

## Contracts

| Contract | What it does |
| --- | --- |
| [`VeriTixFactory`](foundry/src/VeriTixFactory.sol) | Deploys one `VeriTixEvent` per event, keeps a registry of them and limits how many one organizer can create. Its owner sets the global resale cap, the default organizer fee and the event creation fee, and can pause the creation of new events. |
| [`VeriTixEvent`](foundry/src/VeriTixEvent.sol) | Holds the tickets for one event, from sale to check-in. |
| [`VeriTix`](foundry/src/VeriTix.sol) | The earlier version, which kept every event in a single contract. |

In `VeriTixEvent`:

- `mintTicket` sells a ticket at its exact face price.
- Direct transfers are blocked. An owner who wants to sell calls `listTicket` with an asking price, which can't be above the resale cap, and can take the ticket off sale with `cancelListing`.
- `resaleTicket` buys a listed ticket at exactly the asking price and pays the organizer a fee. A ticket that is not listed can't be bought.
- `refund` burns a ticket and returns its face price. After the organizer cancels an event, `cancelRefund` does the same.
- `checkIn` marks a ticket as used, which blocks resale and ordinary refunds.

## Known limits

- `VeriTixEvent` has no withdraw function yet, so an organizer can't collect the money from ticket sales.
- Refunds pay the face price, not the price paid in a resale.

## Build and test

You need [Foundry](https://book.getfoundry.sh/getting-started/installation). The libraries are included in the repository.

```bash
git clone https://github.com/Darkartt/VeriTix.git
cd VeriTix/foundry
forge build
forge test
```

The contracts are compiled through the Solidity IR pipeline, so the first build takes a few minutes. The default settings run 10,000 cases per fuzz test.

The tests in [`foundry/test`](foundry/test) cover minting, resale, refunds, check-in, access control, reentrancy, payment edge cases, ERC-721 compliance and gas use.

To deploy to a local chain, start `anvil` and run one of the scripts in [`foundry/script`](foundry/script).

## Frontend

The Next.js frontend is not part of this repository. The `frontend` entry is an empty link left over from development.

## License

[MIT](LICENSE)
