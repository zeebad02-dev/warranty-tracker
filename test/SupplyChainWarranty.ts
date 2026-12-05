import assert from "node:assert/strict";
import { describe, it } from "node:test";
import { network } from "hardhat";

describe("SupplyChainWarranty", async function () {
  const { viem } = await network.connect();
  const testClient = await viem.getTestClient();
  const [manufacturer, customer1, customer2, serviceCenter, stranger] =
    await viem.getWalletClients();

  it("completes full lifecycle: register -> activate -> transfer -> claim -> repair", async function () {
    const warranty = await viem.deployContract("SupplyChainWarranty");

    await warranty.write.authorizeServiceCenter([serviceCenter.account.address, true]);
    await warranty.write.registerProduct(["SN-1001", "ProLaptop X1", 365n]);

    await warranty.write.activateWarranty([1n], { account: customer1.account });
    let [product, isValid] = await warranty.read.getProductDetails([1n]);
    assert.equal(product.currentOwner.toLowerCase(), customer1.account.address.toLowerCase());
    assert.equal(product.status, 1); // ACTIVE
    assert.equal(isValid, true);

    await warranty.write.transferOwnership([1n, customer2.account.address], {
      account: customer1.account,
    });
    [product] = await warranty.read.getProductDetails([1n]);
    assert.equal(product.currentOwner.toLowerCase(), customer2.account.address.toLowerCase());

    await warranty.write.openClaim([1n, "Screen flickering"], {
      account: customer2.account,
    });
    [product] = await warranty.read.getProductDetails([1n]);
    assert.equal(product.status, 2); // CLAIM_PENDING

    await warranty.write.completeRepair([1n, "Replaced display cable"], {
      account: serviceCenter.account,
    });
    [product] = await warranty.read.getProductDetails([1n]);
    assert.equal(product.status, 1); // ACTIVE
    assert.equal(product.repairCount, 1n);

    const history = await warranty.read.getRepairHistory([1n]);
    assert.deepEqual(history, ["Replaced display cable"]);
  });

  it("enforces access control and rejects unauthorized callers", async function () {
    const warranty = await viem.deployContract("SupplyChainWarranty");

    await assert.rejects(
      warranty.write.registerProduct(["SN-9999", "FakeItem", 30n], {
        account: stranger.account,
      }),
      /Only manufacturer can perform this action/
    );

    await warranty.write.registerProduct(["SN-1002", "Phone Z", 180n]);
    await warranty.write.activateWarranty([1n], { account: customer1.account });

    await assert.rejects(
      warranty.write.transferOwnership([1n, stranger.account.address], {
        account: stranger.account,
      }),
      /Caller is not the current owner/
    );
  });

  it("locks product permanently when voided and rejects expired claims", async function () {
    const warranty = await viem.deployContract("SupplyChainWarranty");
    await warranty.write.authorizeServiceCenter([serviceCenter.account.address, true]);

    await warranty.write.registerProduct(["SN-1003", "Watch S", 365n]);
    await warranty.write.activateWarranty([1n], { account: customer1.account });
    await warranty.write.voidWarranty([1n, "Water damage detected"], {
      account: serviceCenter.account,
    });

    await assert.rejects(
      warranty.write.openClaim([1n, "Battery dead"], { account: customer1.account }),
      /Warranty must be ACTIVE to open a claim/
    );

    await warranty.write.registerProduct(["SN-1004", "Headphones", 10n]);
    await warranty.write.activateWarranty([2n], { account: customer1.account });

    await testClient.increaseTime({ seconds: 11 * 24 * 60 * 60 });
    await testClient.mine({ blocks: 1 });

    await assert.rejects(
      warranty.write.openClaim([2n, "Left ear broken"], { account: customer1.account }),
      /Warranty has expired/
    );
  });
});