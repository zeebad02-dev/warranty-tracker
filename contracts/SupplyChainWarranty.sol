// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

contract SupplyChainWarranty {
    enum Status {
        MANUFACTURED,
        ACTIVE,
        CLAIM_PENDING,
        REPLACED, // Terminal state
        VOIDED    // Terminal state
    }

    struct Product {
        uint256 id;
        string serialNumber;
        string model;
        address currentOwner;
        uint256 warrantyDuration; // in seconds
        uint256 expiresAt;
        uint256 repairCount;
        Status status;
    }

    address public manufacturer;
    uint256 public nextProductId = 1;

    mapping(uint256 => Product) public products;
    mapping(address => bool) public authorizedServiceCenters;
    mapping(uint256 => string[]) private repairHistory;

    event ServiceCenterAuthorized(address indexed center, bool authorized);
    event ProductRegistered(uint256 indexed productId, string serialNumber, string model, uint256 warrantyDuration);
    event WarrantyActivated(uint256 indexed productId, address indexed buyer, uint256 expiresAt);
    event OwnershipTransferred(uint256 indexed productId, address indexed from, address indexed to);
    event ClaimOpened(uint256 indexed productId, address indexed owner, string issueDescription);
    event RepairCompleted(uint256 indexed productId, address indexed serviceCenter, string repairNote);
    event WarrantyTerminated(uint256 indexed productId, Status finalStatus, string reason);

    modifier onlyManufacturer() {
        require(msg.sender == manufacturer, "Only manufacturer can perform this action");
        _;
    }

    modifier onlyServiceCenter() {
        require(authorizedServiceCenters[msg.sender], "Caller is not an authorized service center");
        _;
    }

    modifier onlyProductOwner(uint256 _productId) {
        require(products[_productId].id != 0, "Product does not exist");
        require(products[_productId].currentOwner == msg.sender, "Caller is not the current owner");
        _;
    }

    constructor() {
        manufacturer = msg.sender;
    }

    function authorizeServiceCenter(address _center, bool _status) external onlyManufacturer {
        require(_center != address(0), "Invalid service center address");
        authorizedServiceCenters[_center] = _status;
        emit ServiceCenterAuthorized(_center, _status);
    }

    function registerProduct(
        string calldata _serialNumber,
        string calldata _model,
        uint256 _warrantyDays
    ) external onlyManufacturer returns (uint256) {
        require(bytes(_serialNumber).length > 0, "Serial number required");
        require(bytes(_model).length > 0, "Model name required");
        require(_warrantyDays > 0, "Warranty duration must be > 0");

        uint256 productId = nextProductId++;
        uint256 durationSeconds = _warrantyDays * 1 days;

        products[productId] = Product({
            id: productId,
            serialNumber: _serialNumber,
            model: _model,
            currentOwner: address(0),
            warrantyDuration: durationSeconds,
            expiresAt: 0,
            repairCount: 0,
            status: Status.MANUFACTURED
        });

        emit ProductRegistered(productId, _serialNumber, _model, durationSeconds);
        return productId;
    }

    function activateWarranty(uint256 _productId) external {
        Product storage item = products[_productId];
        require(item.id != 0, "Product does not exist");
        require(item.status == Status.MANUFACTURED, "Warranty already activated or invalid");

        item.currentOwner = msg.sender;
        item.expiresAt = block.timestamp + item.warrantyDuration;
        item.status = Status.ACTIVE;

        emit WarrantyActivated(_productId, msg.sender, item.expiresAt);
    }

    function transferOwnership(uint256 _productId, address _newOwner) external onlyProductOwner(_productId) {
        require(_newOwner != address(0) && _newOwner != msg.sender, "Invalid new owner");
        Product storage item = products[_productId];
        require(item.status == Status.ACTIVE, "Item must be ACTIVE to transfer");

        address previousOwner = item.currentOwner;
        item.currentOwner = _newOwner;

        emit OwnershipTransferred(_productId, previousOwner, _newOwner);
    }

    function openClaim(uint256 _productId, string calldata _issueDescription) external onlyProductOwner(_productId) {
        Product storage item = products[_productId];
        require(item.status == Status.ACTIVE, "Warranty must be ACTIVE to open a claim");
        require(block.timestamp <= item.expiresAt, "Warranty has expired");

        item.status = Status.CLAIM_PENDING;
        emit ClaimOpened(_productId, msg.sender, _issueDescription);
    }

    function completeRepair(uint256 _productId, string calldata _repairNote) external onlyServiceCenter {
        Product storage item = products[_productId];
        require(item.id != 0, "Product does not exist");
        require(item.status == Status.CLAIM_PENDING, "No pending claim for this product");

        item.repairCount += 1;
        item.status = Status.ACTIVE;
        repairHistory[_productId].push(_repairNote);

        emit RepairCompleted(_productId, msg.sender, _repairNote);
    }

    function markReplaced(uint256 _productId, string calldata _note) external onlyServiceCenter {
        Product storage item = products[_productId];
        require(item.id != 0, "Product does not exist");
        require(item.status == Status.CLAIM_PENDING, "Item must have a pending claim to replace");

        item.status = Status.REPLACED;
        repairHistory[_productId].push(_note);

        emit WarrantyTerminated(_productId, Status.REPLACED, _note);
    }

    function voidWarranty(uint256 _productId, string calldata _reason) external onlyServiceCenter {
        Product storage item = products[_productId];
        require(item.id != 0, "Product does not exist");
        require(
            item.status == Status.ACTIVE || item.status == Status.CLAIM_PENDING,
            "Warranty is already terminal or not yet active"
        );

        item.status = Status.VOIDED;
        repairHistory[_productId].push(_reason);

        emit WarrantyTerminated(_productId, Status.VOIDED, _reason);
    }

    function getProductDetails(uint256 _productId) external view returns (Product memory product, bool isValidNow) {
        Product memory item = products[_productId];
        require(item.id != 0, "Product does not exist");

        bool valid = (item.status == Status.ACTIVE || item.status == Status.CLAIM_PENDING)
            && (block.timestamp <= item.expiresAt);

        return (item, valid);
    }

    function getRepairHistory(uint256 _productId) external view returns (string[] memory) {
        require(products[_productId].id != 0, "Product does not exist");
        return repairHistory[_productId];
    }
}