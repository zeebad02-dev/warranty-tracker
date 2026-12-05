# Decentralized Supply Chain & Product Warranty Tracker

A Solidity smart contract and Hardhat 3 DApp built for **Web3 Programming** (University of Debrecen, Faculty of Informatics). The system tracks physical products from manufacturing through retail activation, secondhand ownership transfers, and authorized warranty repairs.

## Roles & Access Control
* **Manufacturer (`onlyManufacturer`):** Deploys the contract, registers new products (`serialNumber`, `model`, `warrantyDays`), and authorizes/revokes official service centers.
* **Customer (`onlyProductOwner`):** Activates the warranty upon retail purchase, transfers ownership + remaining warranty to a secondhand buyer, and submits repair claims.
* **Authorized Service Center (`onlyServiceCenter`):** Logs completed repairs (returning the product to `ACTIVE`) or terminates the warranty as `REPLACED` or `VOIDED`.

## Warranty Lifecycle State Machine

```text
  [ registerProduct() ]
           │
           ▼
   ┌───────────────┐
   │ MANUFACTURED  │
   └───────┬───────┘
           │ activateWarranty()
           ▼
   ┌───────────────┐ ◄─── completeRepair() ───┐
   │    ACTIVE     │                          │
   └───┬───────┬───┘                          │
       │       │ openClaim()                  │
       │       ▼                              │
       │  ┌───────────────┐                   │
       │  │ CLAIM_PENDING ├───────────────────┘
       │  └───┬───────┬───┘
       │      │       │ markReplaced()
       │      │       ▼
       │      │  ┌───────────────┐
       │      │  │   REPLACED    │  (Terminal)
       │      │  └───────────────┘
       │      │
       ▼      ▼ voidWarranty()
   ┌───────────────┐
   │    VOIDED     │  (Terminal)
   └───────────────┘