import { network } from "hardhat";

async function main() {
  const { viem } = await network.connect();
  const [manufacturer, customer1, customer2, serviceCenter] =
    await viem.getWalletClients();

  const warranty = await viem.deployContract("SupplyChainWarranty");
  console.log("Deployed SupplyChainWarranty to:", warranty.address);

  await warranty.write.authorizeServiceCenter([serviceCenter.account.address, true]);
  console.log("1. Authorized Service Center:", serviceCenter.account.address);

  await warranty.write.registerProduct(["SN-2026-001", "ProLaptop X1", 365n]);
  console.log("2. Registered Product #1 (SN-2026-001)");

  await warranty.write.activateWarranty([1n], { account: customer1.account });
  console.log("3. Warranty Activated by Customer 1:", customer1.account.address);

  await warranty.write.transferOwnership([1n, customer2.account.address], {
    account: customer1.account,
  });
  console.log("4. Ownership Transferred to Customer 2:", customer2.account.address);

  await warranty.write.openClaim([1n, "Screen flickering"], {
    account: customer2.account,
  });
  console.log("5. Claim Opened by Customer 2");

  await warranty.write.completeRepair([1n, "Replaced display cable"], {
    account: serviceCenter.account,
  });
  console.log("6. Repair Completed by Service Center");

  const [product, isValid] = await warranty.read.getProductDetails([1n]);
  const history = await warranty.read.getRepairHistory([1n]);
  console.log("Final Product Status:", product.status, "| Valid Now:", isValid);
  console.log("Repair History:", history);
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});