import { buildModule } from "@nomicfoundation/hardhat-ignition/modules";

export default buildModule("WarrantyModule", (m) => {
  // 1. Deploy SupplyChainWarranty (deployer becomes manufacturer)
  const warranty = m.contract("SupplyChainWarranty");

  // 2. Seed one sample product so you have initial data ready for testing
  m.call(warranty, "registerProduct", ["SN-2026-001", "ProLaptop X1", 365n]);

  return { warranty };
});