/* ShipSmart-SQL - consolidated script (scripts 01 to 12 in order). Sample data is SYNTHETIC.
   Re-running drops and recreates the ShipSmart tables. */

-- ===== database/01_create_database.sql =====
/* ShipSmart-SQL | 01 - Create the database
   Target: Microsoft SQL Server 2017 or later (including Express and Developer editions) */
USE master;
GO

IF DB_ID(N'ShipSmartDB') IS NULL
    CREATE DATABASE ShipSmartDB;
GO

USE ShipSmartDB;
GO

GO

-- ===== database/02_create_tables.sql =====
/* ShipSmart-SQL | 02 - Create tables and constraints
   WARNING: re-running this script drops and recreates the ShipSmart tables. */
USE ShipSmartDB;
GO

-- Drop child tables before parent tables so foreign keys are not violated
DROP TABLE IF EXISTS dbo.TrackingEvents;
DROP TABLE IF EXISTS dbo.ShipmentItems;
DROP TABLE IF EXISTS dbo.Shipments;
DROP TABLE IF EXISTS dbo.ServiceTypes;
DROP TABLE IF EXISTS dbo.DeliveryPartners;
DROP TABLE IF EXISTS dbo.Warehouses;
DROP TABLE IF EXISTS dbo.Customers;
GO

CREATE TABLE dbo.Customers (
    CustomerID       INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Customers PRIMARY KEY,
    CustomerName     NVARCHAR(100) NOT NULL,
    Email            VARCHAR(120)  NOT NULL CONSTRAINT UQ_Customers_Email UNIQUE,
    Phone            VARCHAR(15)   NOT NULL CONSTRAINT UQ_Customers_Phone UNIQUE,
    City             NVARCHAR(60)  NOT NULL,
    StateName        NVARCHAR(60)  NOT NULL,
    CustomerType     VARCHAR(20)   NOT NULL
        CONSTRAINT DF_Customers_Type DEFAULT 'Individual'
        CONSTRAINT CK_Customers_Type CHECK (CustomerType IN ('Individual', 'Business')),
    RegistrationDate DATE NOT NULL CONSTRAINT DF_Customers_RegDate DEFAULT CAST(GETDATE() AS DATE)
);

CREATE TABLE dbo.Warehouses (
    WarehouseID   INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Warehouses PRIMARY KEY,
    WarehouseCode VARCHAR(10)   NOT NULL CONSTRAINT UQ_Warehouses_Code UNIQUE,
    WarehouseName NVARCHAR(100) NOT NULL,
    City          NVARCHAR(60)  NOT NULL,
    StateName     NVARCHAR(60)  NOT NULL,
    Capacity      INT NOT NULL CONSTRAINT CK_Warehouses_Capacity CHECK (Capacity > 0),
    IsActive      BIT NOT NULL CONSTRAINT DF_Warehouses_Active DEFAULT 1
);

CREATE TABLE dbo.DeliveryPartners (
    PartnerID    INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_DeliveryPartners PRIMARY KEY,
    PartnerName  NVARCHAR(100) NOT NULL CONSTRAINT UQ_Partners_Name UNIQUE,
    ContactEmail VARCHAR(120)  NOT NULL CONSTRAINT UQ_Partners_Email UNIQUE,
    VehicleType  VARCHAR(20)   NOT NULL
        CONSTRAINT CK_Partners_Vehicle CHECK (VehicleType IN ('Bike', 'Van', 'Truck', 'Air Cargo')),
    Rating       DECIMAL(2,1)  NULL
        CONSTRAINT CK_Partners_Rating CHECK (Rating BETWEEN 1.0 AND 5.0),
    JoinedDate   DATE NOT NULL,
    IsActive     BIT  NOT NULL CONSTRAINT DF_Partners_Active DEFAULT 1
);

CREATE TABLE dbo.ServiceTypes (
    ServiceTypeID INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_ServiceTypes PRIMARY KEY,
    ServiceName   VARCHAR(40)   NOT NULL CONSTRAINT UQ_ServiceTypes_Name UNIQUE,
    BaseCharge    DECIMAL(10,2) NOT NULL CONSTRAINT CK_ServiceTypes_Base CHECK (BaseCharge >= 0),
    RatePerKg     DECIMAL(10,2) NOT NULL CONSTRAINT CK_ServiceTypes_Rate CHECK (RatePerKg > 0),
    PromisedDays  TINYINT       NOT NULL CONSTRAINT CK_ServiceTypes_Days CHECK (PromisedDays BETWEEN 1 AND 30)
);

CREATE TABLE dbo.Shipments (
    ShipmentID           INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Shipments PRIMARY KEY,
    TrackingNumber       VARCHAR(20)  NOT NULL CONSTRAINT UQ_Shipments_Tracking UNIQUE,
    CustomerID           INT NOT NULL CONSTRAINT FK_Shipments_Customers
                             REFERENCES dbo.Customers (CustomerID),
    WarehouseID          INT NOT NULL CONSTRAINT FK_Shipments_Warehouses
                             REFERENCES dbo.Warehouses (WarehouseID),
    PartnerID            INT NULL CONSTRAINT FK_Shipments_Partners      -- NULL until assigned
                             REFERENCES dbo.DeliveryPartners (PartnerID),
    ServiceTypeID        INT NOT NULL CONSTRAINT FK_Shipments_ServiceTypes
                             REFERENCES dbo.ServiceTypes (ServiceTypeID),
    RecipientName        NVARCHAR(100) NOT NULL,
    DestinationCity      NVARCHAR(60)  NOT NULL,
    BookingDate          DATETIME2(0)  NOT NULL CONSTRAINT DF_Shipments_Booking DEFAULT SYSDATETIME(),
    PromisedDeliveryDate DATE          NOT NULL,
    DeliveredDate        DATETIME2(0)  NULL,
    ShipmentStatus       VARCHAR(20)   NOT NULL CONSTRAINT DF_Shipments_Status DEFAULT 'Booked',
    TotalWeightKg        DECIMAL(8,2)  NOT NULL CONSTRAINT CK_Shipments_Weight CHECK (TotalWeightKg > 0),
    ShippingCharge       DECIMAL(10,2) NOT NULL CONSTRAINT CK_Shipments_Charge CHECK (ShippingCharge >= 0),
    PaymentMode          VARCHAR(10)   NOT NULL CONSTRAINT DF_Shipments_Payment DEFAULT 'Prepaid',

    CONSTRAINT CK_Shipments_Status CHECK (ShipmentStatus IN
        ('Booked', 'Picked Up', 'In Transit', 'Out for Delivery', 'Delivered', 'Returned', 'Cancelled')),
    CONSTRAINT CK_Shipments_Payment CHECK (PaymentMode IN ('Prepaid', 'COD')),
    CONSTRAINT CK_Shipments_Promised CHECK (PromisedDeliveryDate >= CAST(BookingDate AS DATE)),
    -- A delivered shipment must have a delivery time; any other status must not
    CONSTRAINT CK_Shipments_Delivered CHECK (
        (ShipmentStatus = 'Delivered' AND DeliveredDate IS NOT NULL AND DeliveredDate >= BookingDate)
        OR (ShipmentStatus <> 'Delivered' AND DeliveredDate IS NULL))
);

CREATE TABLE dbo.ShipmentItems (
    ItemID        INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_ShipmentItems PRIMARY KEY,
    ShipmentID    INT NOT NULL CONSTRAINT FK_Items_Shipments
                      REFERENCES dbo.Shipments (ShipmentID),
    ItemName      NVARCHAR(100) NOT NULL,
    Category      VARCHAR(30)   NOT NULL,
    Quantity      INT           NOT NULL CONSTRAINT DF_Items_Qty DEFAULT 1
                                CONSTRAINT CK_Items_Qty CHECK (Quantity > 0),
    UnitWeightKg  DECIMAL(8,2)  NOT NULL CONSTRAINT CK_Items_Weight CHECK (UnitWeightKg > 0),
    DeclaredValue DECIMAL(10,2) NOT NULL CONSTRAINT CK_Items_Value CHECK (DeclaredValue >= 0),
    CONSTRAINT UQ_Items_Shipment_Name UNIQUE (ShipmentID, ItemName)
);

CREATE TABLE dbo.TrackingEvents (
    EventID       INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_TrackingEvents PRIMARY KEY,
    ShipmentID    INT NOT NULL CONSTRAINT FK_Events_Shipments
                      REFERENCES dbo.Shipments (ShipmentID),
    EventStatus   VARCHAR(20)   NOT NULL CONSTRAINT CK_Events_Status CHECK (EventStatus IN
        ('Booked', 'Picked Up', 'In Transit', 'Arrived at Hub', 'Out for Delivery',
         'Delivery Attempted', 'Delivered', 'Returned', 'Cancelled')),
    EventLocation NVARCHAR(100) NOT NULL,
    EventTime     DATETIME2(0)  NOT NULL CONSTRAINT DF_Events_Time DEFAULT SYSDATETIME(),
    Remarks       NVARCHAR(200) NULL,
    CONSTRAINT UQ_Events_Shipment_Status_Time UNIQUE (ShipmentID, EventStatus, EventTime)
);
GO

GO

-- ===== database/03_insert_sample_data.sql =====
/* ShipSmart-SQL | 03 - Insert SYNTHETIC sample data
   All names, emails, phone numbers, companies and transactions are fictitious.
   Run 02_create_tables.sql first (this script expects empty tables). */
USE ShipSmartDB;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

SET IDENTITY_INSERT dbo.Customers ON;
INSERT INTO dbo.Customers (CustomerID, CustomerName, Email, Phone, City, StateName, CustomerType, RegistrationDate)
VALUES
    (1, N'Aarav Sharma', 'aarav.sharma@example.com', '9000000001', N'Delhi', N'Delhi', 'Individual', '2025-01-19'),
    (2, N'Diya Nair', 'diya.nair@example.com', '9000000002', N'Jaipur', N'Rajasthan', 'Individual', '2025-01-28'),
    (3, N'Vivaan Reddy', 'vivaan.reddy@example.com', '9000000003', N'Mumbai', N'Maharashtra', 'Individual', '2025-02-06'),
    (4, N'Ananya Iyer', 'ananya.iyer@example.com', '9000000004', N'Kochi', N'Kerala', 'Individual', '2025-02-15'),
    (5, N'Aditya Verma', 'aditya.verma@example.com', '9000000005', N'Bengaluru', N'Karnataka', 'Individual', '2025-02-24'),
    (6, N'Ishita Banerjee', 'ishita.banerjee@example.com', '9000000006', N'Kolkata', N'West Bengal', 'Individual', '2025-03-05'),
    (7, N'Arjun Menon', 'arjun.menon@example.com', '9000000007', N'Lucknow', N'Uttar Pradesh', 'Individual', '2025-03-14'),
    (8, N'Kavya Rao', 'kavya.rao@example.com', '9000000008', N'Pune', N'Maharashtra', 'Individual', '2025-03-23'),
    (9, N'Rohan Gupta', 'rohan.gupta@example.com', '9000000009', N'Coimbatore', N'Tamil Nadu', 'Individual', '2025-04-01'),
    (10, N'Meera Pillai', 'meera.pillai@example.com', '9000000010', N'Hyderabad', N'Telangana', 'Individual', '2025-04-10'),
    (11, N'Karthik Subramanian', 'karthik.subramanian@example.com', '9000000011', N'Ahmedabad', N'Gujarat', 'Individual', '2025-04-19'),
    (12, N'Sneha Kulkarni', 'sneha.kulkarni@example.com', '9000000012', N'Chennai', N'Tamil Nadu', 'Individual', '2025-04-28'),
    (13, N'Rahul Joshi', 'rahul.joshi@example.com', '9000000013', N'Delhi', N'Delhi', 'Individual', '2025-05-07'),
    (14, N'Pooja Desai', 'pooja.desai@example.com', '9000000014', N'Jaipur', N'Rajasthan', 'Individual', '2025-05-16'),
    (15, N'Vikram Singh', 'vikram.singh@example.com', '9000000015', N'Mumbai', N'Maharashtra', 'Individual', '2025-05-25'),
    (16, N'Nisha Thomas', 'nisha.thomas@example.com', '9000000016', N'Kochi', N'Kerala', 'Individual', '2025-06-03'),
    (17, N'Suresh Kumar', 'suresh.kumar@example.com', '9000000017', N'Bengaluru', N'Karnataka', 'Individual', '2025-06-12'),
    (18, N'Priya Raman', 'priya.raman@example.com', '9000000018', N'Kolkata', N'West Bengal', 'Individual', '2025-06-21'),
    (19, N'Amit Patel', 'amit.patel@example.com', '9000000019', N'Lucknow', N'Uttar Pradesh', 'Individual', '2025-06-30'),
    (20, N'Divya Krishnan', 'divya.krishnan@example.com', '9000000020', N'Pune', N'Maharashtra', 'Individual', '2025-07-09'),
    (21, N'Manoj Das', 'manoj.das@example.com', '9000000021', N'Coimbatore', N'Tamil Nadu', 'Individual', '2025-07-18'),
    (22, N'Shreya Ghosh', 'shreya.ghosh@example.com', '9000000022', N'Hyderabad', N'Telangana', 'Individual', '2025-07-27'),
    (23, N'Harish Babu', 'harish.babu@example.com', '9000000023', N'Ahmedabad', N'Gujarat', 'Individual', '2025-08-05'),
    (24, N'Lakshmi Narayanan', 'lakshmi.narayanan@example.com', '9000000024', N'Chennai', N'Tamil Nadu', 'Individual', '2025-08-14'),
    (25, N'Farhan Ali', 'farhan.ali@example.com', '9000000025', N'Delhi', N'Delhi', 'Individual', '2025-08-23'),
    (26, N'Neha Kapoor', 'neha.kapoor@example.com', '9000000026', N'Jaipur', N'Rajasthan', 'Individual', '2025-09-01'),
    (27, N'Zentro Electronics', 'zentro.electronics@example.com', '9000000027', N'Mumbai', N'Maharashtra', 'Business', '2025-09-10'),
    (28, N'BluePeak Textiles', 'bluepeak.textiles@example.com', '9000000028', N'Kochi', N'Kerala', 'Business', '2025-09-19'),
    (29, N'Nimbus Pharma Supplies', 'nimbus.pharma.supplies@example.com', '9000000029', N'Bengaluru', N'Karnataka', 'Business', '2025-09-28'),
    (30, N'GreenLeaf Organics', 'greenleaf.organics@example.com', '9000000030', N'Kolkata', N'West Bengal', 'Business', '2025-10-07'),
    (31, N'Orbit Auto Parts', 'orbit.auto.parts@example.com', '9000000031', N'Lucknow', N'Uttar Pradesh', 'Business', '2025-10-16'),
    (32, N'Lotus Home Decor', 'lotus.home.decor@example.com', '9000000032', N'Pune', N'Maharashtra', 'Business', '2025-10-25'),
    (33, N'Pixel Office Solutions', 'pixel.office.solutions@example.com', '9000000033', N'Coimbatore', N'Tamil Nadu', 'Business', '2025-11-03'),
    (34, N'Coral Fashion Hub', 'coral.fashion.hub@example.com', '9000000034', N'Hyderabad', N'Telangana', 'Business', '2025-11-12'),
    (35, N'Vertex Tools and Hardware', 'vertex.tools.and.hardware@example.com', '9000000035', N'Ahmedabad', N'Gujarat', 'Business', '2025-11-21'),
    (36, N'Saffron Foods', 'saffron.foods@example.com', '9000000036', N'Chennai', N'Tamil Nadu', 'Business', '2025-11-30');
SET IDENTITY_INSERT dbo.Customers OFF;
GO
SET IDENTITY_INSERT dbo.Warehouses ON;
INSERT INTO dbo.Warehouses (WarehouseID, WarehouseCode, WarehouseName, City, StateName, Capacity, IsActive)
VALUES
    (1, 'MAA01', N'Chennai Central Hub', N'Chennai', N'Tamil Nadu', 12000, 1),
    (2, 'BLR01', N'Bengaluru Tech Park Hub', N'Bengaluru', N'Karnataka', 10000, 1),
    (3, 'HYD01', N'Hyderabad Distribution Centre', N'Hyderabad', N'Telangana', 8000, 1),
    (4, 'BOM01', N'Mumbai Gateway Hub', N'Mumbai', N'Maharashtra', 15000, 1),
    (5, 'DEL01', N'Delhi North Hub', N'Delhi', N'Delhi', 14000, 1),
    (6, 'CCU01', N'Kolkata East Hub', N'Kolkata', N'West Bengal', 7000, 1);
SET IDENTITY_INSERT dbo.Warehouses OFF;
GO
SET IDENTITY_INSERT dbo.DeliveryPartners ON;
INSERT INTO dbo.DeliveryPartners (PartnerID, PartnerName, ContactEmail, VehicleType, Rating, JoinedDate, IsActive)
VALUES
    (1, N'SwiftKart Logistics', 'swiftkart@example.com', 'Van', 4.6, '2023-03-03', 1),
    (2, N'RoadRunner Express', 'roadrunner@example.com', 'Truck', 4.1, '2023-04-19', 1),
    (3, N'SkyBridge Cargo', 'skybridge@example.com', 'Air Cargo', 4.7, '2023-06-05', 1),
    (4, N'CityWheels Couriers', 'citywheels@example.com', 'Bike', 4.3, '2023-07-22', 1),
    (5, N'TransIndia Movers', 'transindia@example.com', 'Truck', 3.8, '2023-09-07', 1),
    (6, N'QuickDrop Services', 'quickdrop@example.com', 'Bike', 4.0, '2023-10-24', 1),
    (7, N'BlueArrow Freight', 'bluearrow@example.com', 'Truck', 4.2, '2023-12-10', 1),
    (8, N'MetroLink Delivery', 'metrolink@example.com', 'Van', 4.4, '2024-01-26', 1),
    (9, N'PrimeRoute Carriers', 'primeroute@example.com', 'Van', 3.9, '2024-03-13', 1),
    (10, N'AeroSwift Air', 'aeroswift@example.com', 'Air Cargo', 4.5, '2024-04-29', 1),
    (11, N'GreenMile EV Fleet', 'greenmile@example.com', 'Van', 4.4, '2024-06-15', 1),
    (12, N'NorthStar Haulers', 'northstar@example.com', 'Truck', NULL, '2026-11-20', 0);
SET IDENTITY_INSERT dbo.DeliveryPartners OFF;
GO
SET IDENTITY_INSERT dbo.ServiceTypes ON;
INSERT INTO dbo.ServiceTypes (ServiceTypeID, ServiceName, BaseCharge, RatePerKg, PromisedDays)
VALUES
    (1, 'Economy', 40.00, 18.00, 7),
    (2, 'Standard', 60.00, 25.00, 5),
    (3, 'Express', 120.00, 40.00, 3),
    (4, 'Priority Overnight', 220.00, 70.00, 1),
    (5, 'Heavy Freight', 300.00, 12.00, 8);
SET IDENTITY_INSERT dbo.ServiceTypes OFF;
GO
SET IDENTITY_INSERT dbo.Shipments ON;
INSERT INTO dbo.Shipments (ShipmentID, TrackingNumber, CustomerID, WarehouseID, PartnerID, ServiceTypeID, RecipientName,
    DestinationCity, BookingDate, PromisedDeliveryDate, DeliveredDate, ShipmentStatus, TotalWeightKg, ShippingCharge, PaymentMode)
VALUES
    (1, 'SS202600001', 23, 5, 3, 2, N'Ishita Banerjee', N'Jaipur', '2026-01-05T13:10:00', '2026-01-10', '2026-01-08T14:15:00', 'Delivered', 5.60, 200.00, 'COD'),
    (2, 'SS202600002', 19, 2, 9, 5, N'Neha Kapoor', N'Ahmedabad', '2026-01-07T09:00:00', '2026-01-15', '2026-01-13T15:45:00', 'Delivered', 48.50, 882.00, 'COD'),
    (3, 'SS202600003', 2, 1, 4, 3, N'Pooja Desai', N'Coimbatore', '2026-01-08T15:45:00', '2026-01-11', NULL, 'Returned', 2.80, 232.00, 'Prepaid'),
    (4, 'SS202600004', 28, 5, 11, 2, N'Shreya Ghosh', N'Coimbatore', '2026-01-13T09:15:00', '2026-01-18', '2026-01-18T15:30:00', 'Delivered', 23.50, 647.50, 'COD'),
    (5, 'SS202600005', 28, 4, 1, 3, N'Aarav Sharma', N'Ahmedabad', '2026-01-14T17:45:00', '2026-01-17', '2026-01-17T14:30:00', 'Delivered', 3.90, 276.00, 'Prepaid'),
    (6, 'SS202600006', 20, 1, 7, 4, N'Neha Kapoor', N'Mumbai', '2026-01-24T17:00:00', '2026-01-25', '2026-01-25T13:15:00', 'Delivered', 6.40, 668.00, 'Prepaid'),
    (7, 'SS202600007', 7, 1, NULL, 2, N'Neha Kapoor', N'Ahmedabad', '2026-02-02T08:45:00', '2026-02-07', NULL, 'Cancelled', 6.30, 217.50, 'COD'),
    (8, 'SS202600008', 31, 3, 3, 1, N'Nisha Thomas', N'Kochi', '2026-02-08T11:15:00', '2026-02-15', '2026-02-15T18:45:00', 'Delivered', 11.25, 242.50, 'Prepaid'),
    (9, 'SS202600009', 24, 4, 3, 4, N'Arjun Menon', N'Kolkata', '2026-02-14T10:00:00', '2026-02-15', '2026-02-15T15:45:00', 'Delivered', 7.10, 717.00, 'Prepaid'),
    (10, 'SS202600010', 1, 2, 4, 3, N'Lakshmi Narayanan', N'Jaipur', '2026-02-16T15:00:00', '2026-02-19', NULL, 'Returned', 5.30, 332.00, 'Prepaid'),
    (11, 'SS202600011', 2, 4, 2, 2, N'Manoj Das', N'Hyderabad', '2026-02-23T08:30:00', '2026-02-28', '2026-02-28T12:45:00', 'Delivered', 2.70, 127.50, 'Prepaid'),
    (12, 'SS202600012', 2, 5, 3, 2, N'Vivaan Reddy', N'Ahmedabad', '2026-02-27T16:10:00', '2026-03-04', '2026-03-02T12:30:00', 'Delivered', 2.50, 122.50, 'COD'),
    (13, 'SS202600013', 32, 4, 11, 3, N'Divya Krishnan', N'Kochi', '2026-03-12T18:15:00', '2026-03-15', '2026-03-13T19:30:00', 'Delivered', 0.20, 128.00, 'Prepaid'),
    (14, 'SS202600014', 32, 4, 9, 1, N'Neha Kapoor', N'Pune', '2026-03-13T12:00:00', '2026-03-20', '2026-03-22T13:30:00', 'Delivered', 13.40, 281.20, 'Prepaid'),
    (15, 'SS202600015', 2, 3, 1, 3, N'Neha Kapoor', N'Lucknow', '2026-03-23T13:10:00', '2026-03-26', '2026-03-24T18:15:00', 'Delivered', 7.70, 428.00, 'COD'),
    (16, 'SS202600016', 32, 4, 9, 2, N'Karthik Subramanian', N'Pune', '2026-03-24T11:15:00', '2026-03-29', '2026-03-29T18:30:00', 'Delivered', 9.90, 307.50, 'Prepaid'),
    (17, 'SS202600017', 2, 1, 4, 4, N'Meera Pillai', N'Kochi', '2026-03-25T08:45:00', '2026-03-26', '2026-03-26T19:45:00', 'Delivered', 12.60, 1102.00, 'Prepaid'),
    (18, 'SS202600018', 2, 4, 6, 2, N'Priya Raman', N'Kochi', '2026-03-25T15:00:00', '2026-03-30', '2026-03-28T15:30:00', 'Delivered', 3.90, 157.50, 'COD'),
    (19, 'SS202600019', 24, 4, 8, 2, N'Priya Raman', N'Delhi', '2026-04-07T12:30:00', '2026-04-12', '2026-04-10T14:30:00', 'Delivered', 19.50, 547.50, 'Prepaid'),
    (20, 'SS202600020', 31, 6, 8, 3, N'Nisha Thomas', N'Kochi', '2026-04-11T09:00:00', '2026-04-14', '2026-04-13T19:00:00', 'Delivered', 0.20, 128.00, 'Prepaid'),
    (21, 'SS202600021', 13, 4, 2, 1, N'Amit Patel', N'Jaipur', '2026-04-12T11:45:00', '2026-04-19', '2026-04-19T18:45:00', 'Delivered', 5.00, 130.00, 'COD'),
    (22, 'SS202600022', 3, 2, 7, 3, N'Harish Babu', N'Hyderabad', '2026-04-16T12:30:00', '2026-04-19', NULL, 'Picked Up', 9.10, 484.00, 'Prepaid'),
    (23, 'SS202600023', 24, 5, 2, 1, N'Neha Kapoor', N'Bengaluru', '2026-04-21T13:10:00', '2026-04-28', '2026-04-27T14:00:00', 'Delivered', 7.40, 173.20, 'Prepaid'),
    (24, 'SS202600024', 2, 4, 3, 3, N'Rohan Gupta', N'Delhi', '2026-04-23T16:10:00', '2026-04-26', '2026-04-24T12:45:00', 'Delivered', 3.00, 240.00, 'Prepaid'),
    (25, 'SS202600025', 31, 1, 10, 3, N'Nisha Thomas', N'Mumbai', '2026-04-25T08:45:00', '2026-04-28', '2026-04-27T14:45:00', 'Delivered', 3.80, 272.00, 'Prepaid'),
    (26, 'SS202600026', 9, 2, 10, 3, N'Aarav Sharma', N'Coimbatore', '2026-04-29T09:15:00', '2026-05-02', '2026-05-05T17:00:00', 'Delivered', 10.60, 544.00, 'Prepaid'),
    (27, 'SS202600027', 19, 3, 2, 2, N'Ishita Banerjee', N'Coimbatore', '2026-05-01T09:00:00', '2026-05-06', '2026-05-10T13:00:00', 'Delivered', 6.40, 220.00, 'Prepaid'),
    (28, 'SS202600028', 2, 1, 2, 2, N'Arjun Menon', N'Delhi', '2026-05-01T17:10:00', '2026-05-06', '2026-05-05T15:45:00', 'Delivered', 7.40, 245.00, 'COD'),
    (29, 'SS202600029', 1, 3, 10, 4, N'Karthik Subramanian', N'Chennai', '2026-05-05T10:30:00', '2026-05-06', '2026-05-06T14:45:00', 'Delivered', 8.10, 787.00, 'Prepaid'),
    (30, 'SS202600030', 8, 3, 3, 2, N'Aditya Verma', N'Chennai', '2026-05-05T12:30:00', '2026-05-10', '2026-05-09T18:15:00', 'Delivered', 39.00, 1035.00, 'Prepaid'),
    (31, 'SS202600031', 12, 4, 10, 4, N'Manoj Das', N'Kochi', '2026-05-06T12:30:00', '2026-05-07', '2026-05-07T13:30:00', 'Delivered', 14.80, 1256.00, 'COD'),
    (32, 'SS202600032', 1, 4, 1, 4, N'Meera Pillai', N'Pune', '2026-05-07T17:00:00', '2026-05-08', '2026-05-08T13:45:00', 'Delivered', 1.80, 346.00, 'COD'),
    (33, 'SS202600033', 28, 1, 3, 4, N'Vikram Singh', N'Mumbai', '2026-05-08T15:30:00', '2026-05-09', '2026-05-09T15:45:00', 'Delivered', 9.45, 881.50, 'Prepaid'),
    (34, 'SS202600034', 3, 3, 10, 3, N'Rahul Joshi', N'Jaipur', '2026-05-10T17:45:00', '2026-05-13', '2026-05-13T16:45:00', 'Delivered', 6.00, 360.00, 'COD'),
    (35, 'SS202600035', 24, 1, 4, 2, N'Arjun Menon', N'Bengaluru', '2026-05-11T09:30:00', '2026-05-16', '2026-05-15T15:30:00', 'Delivered', 21.60, 600.00, 'Prepaid'),
    (36, 'SS202600036', 27, 4, 7, 3, N'Sneha Kulkarni', N'Hyderabad', '2026-05-12T08:00:00', '2026-05-15', '2026-05-19T14:15:00', 'Delivered', 6.80, 392.00, 'Prepaid'),
    (37, 'SS202600037', 16, 5, 3, 4, N'Rohan Gupta', N'Mumbai', '2026-05-17T11:15:00', '2026-05-18', '2026-05-18T17:00:00', 'Delivered', 3.20, 444.00, 'Prepaid'),
    (38, 'SS202600038', 19, 3, NULL, 3, N'Aditya Verma', N'Kolkata', '2026-05-18T10:30:00', '2026-05-21', NULL, 'Cancelled', 40.20, 1728.00, 'Prepaid'),
    (39, 'SS202600039', 17, 1, 1, 5, N'Pooja Desai', N'Coimbatore', '2026-05-18T16:10:00', '2026-05-26', '2026-05-24T18:00:00', 'Delivered', 30.50, 666.00, 'COD'),
    (40, 'SS202600040', 2, 2, 2, 3, N'Neha Kapoor', N'Ahmedabad', '2026-05-19T10:15:00', '2026-05-22', '2026-05-26T13:15:00', 'Delivered', 25.20, 1128.00, 'Prepaid'),
    (41, 'SS202600041', 24, 6, 2, 4, N'Shreya Ghosh', N'Jaipur', '2026-05-19T15:15:00', '2026-05-20', '2026-05-22T14:30:00', 'Delivered', 13.00, 1130.00, 'COD'),
    (42, 'SS202600042', 31, 1, 9, 2, N'Diya Nair', N'Hyderabad', '2026-05-19T16:30:00', '2026-05-24', '2026-05-23T13:45:00', 'Delivered', 0.65, 76.25, 'COD'),
    (43, 'SS202600043', 19, 5, 3, 3, N'Aditya Verma', N'Bengaluru', '2026-05-19T16:45:00', '2026-05-22', '2026-05-20T13:30:00', 'Delivered', 3.20, 248.00, 'Prepaid'),
    (44, 'SS202600044', 28, 4, 3, 3, N'Pooja Desai', N'Lucknow', '2026-05-23T12:45:00', '2026-05-26', '2026-05-26T15:45:00', 'Delivered', 3.50, 260.00, 'Prepaid'),
    (45, 'SS202600045', 19, 3, 1, 2, N'Diya Nair', N'Bengaluru', '2026-05-29T10:30:00', '2026-06-03', '2026-06-02T13:30:00', 'Delivered', 3.60, 150.00, 'Prepaid'),
    (46, 'SS202600046', 32, 4, 1, 2, N'Ananya Iyer', N'Jaipur', '2026-06-06T18:00:00', '2026-06-11', '2026-06-11T15:15:00', 'Delivered', 11.10, 337.50, 'Prepaid'),
    (47, 'SS202600047', 19, 3, 3, 1, N'Harish Babu', N'Lucknow', '2026-06-10T11:00:00', '2026-06-17', '2026-06-17T16:00:00', 'Delivered', 6.50, 157.00, 'COD'),
    (48, 'SS202600048', 9, 5, 2, 2, N'Ishita Banerjee', N'Lucknow', '2026-06-22T09:45:00', '2026-06-27', NULL, 'Returned', 1.80, 105.00, 'Prepaid'),
    (49, 'SS202600049', 14, 4, 6, 4, N'Pooja Desai', N'Lucknow', '2026-06-26T09:10:00', '2026-06-27', '2026-06-27T16:15:00', 'Delivered', 12.70, 1109.00, 'Prepaid'),
    (50, 'SS202600050', 5, 4, 6, 3, N'Lakshmi Narayanan', N'Pune', '2026-07-14T15:45:00', '2026-07-17', '2026-07-16T17:00:00', 'Delivered', 7.00, 400.00, 'Prepaid'),
    (51, 'SS202600051', 18, 1, 2, 3, N'Aarav Sharma', N'Kolkata', '2026-07-17T08:30:00', '2026-07-20', '2026-07-20T18:30:00', 'Delivered', 15.20, 728.00, 'COD'),
    (52, 'SS202600052', 26, 1, 5, 5, N'Farhan Ali', N'Ahmedabad', '2026-07-28T08:10:00', '2026-08-05', '2026-08-04T16:30:00', 'Delivered', 30.50, 666.00, 'Prepaid'),
    (53, 'SS202600053', 13, 3, 5, 1, N'Farhan Ali', N'Jaipur', '2026-07-29T09:45:00', '2026-08-05', '2026-08-06T14:45:00', 'Delivered', 5.50, 139.00, 'Prepaid'),
    (54, 'SS202600054', 31, 4, 7, 4, N'Diya Nair', N'Delhi', '2026-08-02T15:00:00', '2026-08-03', '2026-08-03T16:45:00', 'Delivered', 5.50, 605.00, 'Prepaid'),
    (55, 'SS202600055', 3, 2, 11, 3, N'Nisha Thomas', N'Coimbatore', '2026-08-06T18:45:00', '2026-08-09', '2026-08-07T19:15:00', 'Delivered', 5.50, 340.00, 'Prepaid'),
    (56, 'SS202600056', 1, 6, 9, 2, N'Divya Krishnan', N'Coimbatore', '2026-08-08T11:45:00', '2026-08-13', NULL, 'Returned', 11.90, 357.50, 'Prepaid'),
    (57, 'SS202600057', 15, 4, 3, 2, N'Harish Babu', N'Jaipur', '2026-08-08T12:00:00', '2026-08-13', NULL, 'In Transit', 6.80, 230.00, 'Prepaid'),
    (58, 'SS202600058', 4, 1, 1, 3, N'Meera Pillai', N'Lucknow', '2026-08-08T16:30:00', '2026-08-11', '2026-08-11T18:30:00', 'Delivered', 3.60, 264.00, 'Prepaid'),
    (59, 'SS202600059', 13, 1, 5, 5, N'Rahul Joshi', N'Hyderabad', '2026-08-12T13:30:00', '2026-08-20', '2026-08-20T12:30:00', 'Delivered', 30.50, 666.00, 'Prepaid'),
    (60, 'SS202600060', 9, 1, 7, 3, N'Sneha Kulkarni', N'Delhi', '2026-08-21T10:30:00', '2026-08-24', '2026-08-22T15:30:00', 'Delivered', 4.00, 280.00, 'Prepaid'),
    (61, 'SS202600061', 28, 4, NULL, 2, N'Farhan Ali', N'Delhi', '2026-08-23T09:10:00', '2026-08-28', NULL, 'Cancelled', 11.10, 337.50, 'Prepaid'),
    (62, 'SS202600062', 3, 3, 10, 2, N'Kavya Rao', N'Chennai', '2026-08-26T13:00:00', '2026-08-31', '2026-08-30T15:45:00', 'Delivered', 9.00, 285.00, 'Prepaid'),
    (63, 'SS202600063', 31, 5, 7, 4, N'Lakshmi Narayanan', N'Kochi', '2026-09-04T16:10:00', '2026-09-05', NULL, 'Returned', 2.05, 363.50, 'Prepaid'),
    (64, 'SS202600064', 29, 2, 2, 4, N'Pooja Desai', N'Kochi', '2026-09-05T16:45:00', '2026-09-06', '2026-09-10T12:15:00', 'Delivered', 9.00, 850.00, 'Prepaid'),
    (65, 'SS202600065', 24, 2, 2, 3, N'Farhan Ali', N'Kolkata', '2026-09-09T15:10:00', '2026-09-12', NULL, 'Returned', 14.90, 716.00, 'Prepaid'),
    (66, 'SS202600066', 28, 1, 9, 3, N'Diya Nair', N'Kochi', '2026-09-20T09:15:00', '2026-09-23', '2026-09-21T19:00:00', 'Delivered', 8.40, 456.00, 'COD'),
    (67, 'SS202600067', 27, 5, 3, 2, N'Pooja Desai', N'Kolkata', '2026-09-20T17:10:00', '2026-09-25', '2026-09-25T17:30:00', 'Delivered', 3.80, 155.00, 'COD'),
    (68, 'SS202600068', 31, 4, 4, 4, N'Karthik Subramanian', N'Ahmedabad', '2026-10-01T08:45:00', '2026-10-02', '2026-10-04T16:30:00', 'Delivered', 7.40, 738.00, 'Prepaid'),
    (69, 'SS202600069', 32, 2, 4, 3, N'Shreya Ghosh', N'Chennai', '2026-10-03T10:10:00', '2026-10-06', '2026-10-09T14:00:00', 'Delivered', 19.70, 908.00, 'COD'),
    (70, 'SS202600070', 9, 1, 9, 1, N'Aarav Sharma', N'Hyderabad', '2026-10-06T11:45:00', '2026-10-13', '2026-10-12T17:30:00', 'Delivered', 31.50, 607.00, 'COD'),
    (71, 'SS202600071', 22, 3, 6, 2, N'Karthik Subramanian', N'Kochi', '2026-10-07T08:00:00', '2026-10-12', NULL, 'Returned', 4.80, 180.00, 'Prepaid'),
    (72, 'SS202600072', 10, 4, 3, 3, N'Sneha Kulkarni', N'Kolkata', '2026-10-07T16:00:00', '2026-10-10', '2026-10-08T14:15:00', 'Delivered', 3.90, 276.00, 'Prepaid'),
    (73, 'SS202600073', 1, 2, 6, 4, N'Vikram Singh', N'Coimbatore', '2026-10-08T08:15:00', '2026-10-09', NULL, 'In Transit', 12.20, 1074.00, 'Prepaid'),
    (74, 'SS202600074', 27, 2, 9, 4, N'Meera Pillai', N'Hyderabad', '2026-10-09T12:45:00', '2026-10-10', '2026-10-10T17:15:00', 'Delivered', 3.70, 479.00, 'COD'),
    (75, 'SS202600075', 1, 2, 6, 3, N'Vivaan Reddy', N'Lucknow', '2026-10-12T09:00:00', '2026-10-15', '2026-10-17T14:30:00', 'Delivered', 0.60, 144.00, 'Prepaid'),
    (76, 'SS202600076', 2, 4, 7, 3, N'Harish Babu', N'Delhi', '2026-10-19T09:00:00', '2026-10-22', '2026-10-22T18:30:00', 'Delivered', 12.30, 612.00, 'Prepaid'),
    (77, 'SS202600077', 21, 2, 2, 2, N'Rohan Gupta', N'Ahmedabad', '2026-10-20T16:15:00', '2026-10-25', '2026-10-26T17:15:00', 'Delivered', 5.70, 202.50, 'Prepaid'),
    (78, 'SS202600078', 1, 1, 11, 1, N'Rahul Joshi', N'Mumbai', '2026-10-23T17:30:00', '2026-10-30', '2026-10-29T16:45:00', 'Delivered', 16.95, 345.10, 'Prepaid'),
    (79, 'SS202600079', 9, 6, 4, 2, N'Sneha Kulkarni', N'Lucknow', '2026-11-04T09:10:00', '2026-11-09', NULL, 'In Transit', 1.60, 100.00, 'COD'),
    (80, 'SS202600080', 13, 2, 6, 2, N'Sneha Kulkarni', N'Kochi', '2026-11-06T13:30:00', '2026-11-11', '2026-11-11T13:15:00', 'Delivered', 1.50, 97.50, 'COD'),
    (81, 'SS202600081', 9, 2, 8, 5, N'Divya Krishnan', N'Mumbai', '2026-11-18T12:00:00', '2026-11-26', '2026-11-26T19:15:00', 'Delivered', 30.50, 666.00, 'Prepaid'),
    (82, 'SS202600082', 13, 2, 10, 3, N'Manoj Das', N'Chennai', '2026-11-19T09:00:00', '2026-11-22', '2026-11-21T16:00:00', 'Delivered', 5.80, 352.00, 'COD'),
    (83, 'SS202600083', 13, 4, 8, 3, N'Karthik Subramanian', N'Hyderabad', '2026-11-23T08:00:00', '2026-11-26', '2026-11-26T13:15:00', 'Delivered', 3.45, 258.00, 'Prepaid'),
    (84, 'SS202600084', 11, 2, NULL, 2, N'Karthik Subramanian', N'Coimbatore', '2026-11-23T17:00:00', '2026-11-28', NULL, 'Cancelled', 4.60, 175.00, 'Prepaid'),
    (85, 'SS202600085', 9, 4, 8, 4, N'Neha Kapoor', N'Delhi', '2026-11-24T10:00:00', '2026-11-25', '2026-11-25T17:45:00', 'Delivered', 6.90, 703.00, 'COD'),
    (86, 'SS202600086', 30, 2, 6, 3, N'Ananya Iyer', N'Kochi', '2026-11-26T08:00:00', '2026-11-29', '2026-11-27T15:30:00', 'Delivered', 4.75, 310.00, 'Prepaid'),
    (87, 'SS202600087', 28, 4, 7, 2, N'Arjun Menon', N'Hyderabad', '2026-11-26T08:00:00', '2026-12-01', NULL, 'In Transit', 24.30, 667.50, 'COD'),
    (88, 'SS202600088', 6, 2, 1, 2, N'Meera Pillai', N'Mumbai', '2026-11-26T10:00:00', '2026-12-01', '2026-11-29T18:45:00', 'Delivered', 29.10, 787.50, 'COD'),
    (89, 'SS202600089', 9, 1, 1, 3, N'Ishita Banerjee', N'Kochi', '2026-11-26T14:00:00', '2026-11-29', NULL, 'Out for Delivery', 6.60, 384.00, 'Prepaid'),
    (90, 'SS202600090', 25, 2, NULL, 2, N'Kavya Rao', N'Ahmedabad', '2026-11-29T10:00:00', '2026-12-04', NULL, 'Booked', 11.00, 335.00, 'Prepaid');
SET IDENTITY_INSERT dbo.Shipments OFF;
GO
SET IDENTITY_INSERT dbo.ShipmentItems ON;
INSERT INTO dbo.ShipmentItems (ItemID, ShipmentID, ItemName, Category, Quantity, UnitWeightKg, DeclaredValue)
VALUES
    (1, 1, N'Power Drill', 'Hardware', 2, 2.80, 4200.00),
    (2, 2, N'Office Chair', 'Furniture', 1, 12.50, 7800.00),
    (3, 2, N'Study Table', 'Furniture', 2, 18.00, 6500.00),
    (4, 3, N'Laptop', 'Electronics', 1, 2.20, 58000.00),
    (5, 3, N'Cotton Kurta Set', 'Apparel', 1, 0.60, 1299.00),
    (6, 4, N'Ceramic Dinner Set', 'Home', 2, 5.50, 3200.00),
    (7, 4, N'Office Chair', 'Furniture', 1, 12.50, 7800.00),
    (8, 5, N'Organic Spice Box', 'Grocery', 1, 1.50, 720.00),
    (9, 5, N'Cotton Kurta Set', 'Apparel', 1, 0.60, 1299.00),
    (10, 5, N'Table Lamp', 'Home', 1, 1.80, 1450.00),
    (11, 6, N'Medicine Kit', 'Healthcare', 1, 0.80, 950.00),
    (12, 6, N'Power Drill', 'Hardware', 2, 2.80, 4200.00),
    (13, 7, N'Laptop', 'Electronics', 1, 2.20, 58000.00),
    (14, 7, N'Medicine Kit', 'Healthcare', 2, 0.80, 950.00),
    (15, 7, N'Textbook Bundle', 'Books', 1, 2.50, 1800.00),
    (16, 8, N'Medicine Kit', 'Healthcare', 3, 0.80, 950.00),
    (17, 8, N'Smartphone', 'Electronics', 1, 0.45, 18999.00),
    (18, 8, N'Power Drill', 'Hardware', 3, 2.80, 4200.00),
    (19, 9, N'Medicine Kit', 'Healthcare', 1, 0.80, 950.00),
    (20, 9, N'Table Lamp', 'Home', 1, 1.80, 1450.00),
    (21, 9, N'LED Monitor', 'Electronics', 1, 4.50, 11500.00),
    (22, 10, N'Textbook Bundle', 'Books', 1, 2.50, 1800.00),
    (23, 10, N'Power Drill', 'Hardware', 1, 2.80, 4200.00),
    (24, 11, N'Wireless Earbuds', 'Electronics', 1, 0.20, 2499.00),
    (25, 11, N'Textbook Bundle', 'Books', 1, 2.50, 1800.00),
    (26, 12, N'Medicine Kit', 'Healthcare', 2, 0.80, 950.00),
    (27, 12, N'Running Shoes', 'Apparel', 1, 0.90, 3499.00),
    (28, 13, N'Wireless Earbuds', 'Electronics', 1, 0.20, 2499.00),
    (29, 14, N'Laptop', 'Electronics', 1, 2.20, 58000.00),
    (30, 14, N'Ceramic Dinner Set', 'Home', 2, 5.50, 3200.00),
    (31, 14, N'Wireless Earbuds', 'Electronics', 1, 0.20, 2499.00),
    (32, 15, N'Wireless Earbuds', 'Electronics', 1, 0.20, 2499.00),
    (33, 15, N'Textbook Bundle', 'Books', 3, 2.50, 1800.00),
    (34, 16, N'Running Shoes', 'Apparel', 1, 0.90, 3499.00),
    (35, 16, N'LED Monitor', 'Electronics', 2, 4.50, 11500.00),
    (36, 17, N'Brake Pad Set', 'Auto Parts', 3, 3.00, 2600.00),
    (37, 17, N'Cotton Kurta Set', 'Apparel', 1, 0.60, 1299.00),
    (38, 17, N'Organic Spice Box', 'Grocery', 2, 1.50, 720.00),
    (39, 18, N'Organic Spice Box', 'Grocery', 2, 1.50, 720.00),
    (40, 18, N'Running Shoes', 'Apparel', 1, 0.90, 3499.00),
    (41, 19, N'Ceramic Dinner Set', 'Home', 3, 5.50, 3200.00),
    (42, 19, N'Organic Spice Box', 'Grocery', 2, 1.50, 720.00),
    (43, 20, N'Wireless Earbuds', 'Electronics', 1, 0.20, 2499.00),
    (44, 21, N'Cotton Kurta Set', 'Apparel', 1, 0.60, 1299.00),
    (45, 21, N'Laptop', 'Electronics', 2, 2.20, 58000.00),
    (46, 22, N'Power Drill', 'Hardware', 1, 2.80, 4200.00),
    (47, 22, N'LED Monitor', 'Electronics', 1, 4.50, 11500.00),
    (48, 22, N'Table Lamp', 'Home', 1, 1.80, 1450.00),
    (49, 23, N'Power Drill', 'Hardware', 2, 2.80, 4200.00),
    (50, 23, N'Table Lamp', 'Home', 1, 1.80, 1450.00),
    (51, 24, N'Brake Pad Set', 'Auto Parts', 1, 3.00, 2600.00),
    (52, 25, N'Wireless Earbuds', 'Electronics', 1, 0.20, 2499.00),
    (53, 25, N'Table Lamp', 'Home', 2, 1.80, 1450.00),
    (54, 26, N'Brake Pad Set', 'Auto Parts', 3, 3.00, 2600.00),
    (55, 26, N'Medicine Kit', 'Healthcare', 2, 0.80, 950.00),
    (56, 27, N'Power Drill', 'Hardware', 2, 2.80, 4200.00),
    (57, 27, N'Medicine Kit', 'Healthcare', 1, 0.80, 950.00),
    (58, 28, N'Laptop', 'Electronics', 1, 2.20, 58000.00),
    (59, 28, N'Medicine Kit', 'Healthcare', 3, 0.80, 950.00),
    (60, 28, N'Power Drill', 'Hardware', 1, 2.80, 4200.00),
    (61, 29, N'Power Drill', 'Hardware', 2, 2.80, 4200.00),
    (62, 29, N'Textbook Bundle', 'Books', 1, 2.50, 1800.00),
    (63, 30, N'Brake Pad Set', 'Auto Parts', 1, 3.00, 2600.00),
    (64, 30, N'Study Table', 'Furniture', 2, 18.00, 6500.00),
    (65, 31, N'Organic Spice Box', 'Grocery', 1, 1.50, 720.00),
    (66, 31, N'Medicine Kit', 'Healthcare', 1, 0.80, 950.00),
    (67, 31, N'Office Chair', 'Furniture', 1, 12.50, 7800.00),
    (68, 32, N'Table Lamp', 'Home', 1, 1.80, 1450.00),
    (69, 33, N'Smartphone', 'Electronics', 1, 0.45, 18999.00),
    (70, 33, N'LED Monitor', 'Electronics', 2, 4.50, 11500.00),
    (71, 34, N'Cotton Kurta Set', 'Apparel', 1, 0.60, 1299.00),
    (72, 34, N'Table Lamp', 'Home', 3, 1.80, 1450.00),
    (73, 35, N'Brake Pad Set', 'Auto Parts', 1, 3.00, 2600.00),
    (74, 35, N'Cotton Kurta Set', 'Apparel', 1, 0.60, 1299.00),
    (75, 35, N'Study Table', 'Furniture', 1, 18.00, 6500.00),
    (76, 36, N'Table Lamp', 'Home', 1, 1.80, 1450.00),
    (77, 36, N'Laptop', 'Electronics', 1, 2.20, 58000.00),
    (78, 36, N'Power Drill', 'Hardware', 1, 2.80, 4200.00),
    (79, 37, N'Medicine Kit', 'Healthcare', 1, 0.80, 950.00),
    (80, 37, N'Cotton Kurta Set', 'Apparel', 1, 0.60, 1299.00),
    (81, 37, N'Running Shoes', 'Apparel', 2, 0.90, 3499.00),
    (82, 38, N'Table Lamp', 'Home', 1, 1.80, 1450.00),
    (83, 38, N'Running Shoes', 'Apparel', 1, 0.90, 3499.00),
    (84, 38, N'Office Chair', 'Furniture', 3, 12.50, 7800.00),
    (85, 39, N'Office Chair', 'Furniture', 1, 12.50, 7800.00),
    (86, 39, N'Study Table', 'Furniture', 1, 18.00, 6500.00),
    (87, 40, N'LED Monitor', 'Electronics', 1, 4.50, 11500.00),
    (88, 40, N'Running Shoes', 'Apparel', 3, 0.90, 3499.00),
    (89, 40, N'Study Table', 'Furniture', 1, 18.00, 6500.00),
    (90, 41, N'Organic Spice Box', 'Grocery', 2, 1.50, 720.00),
    (91, 41, N'LED Monitor', 'Electronics', 1, 4.50, 11500.00),
    (92, 41, N'Ceramic Dinner Set', 'Home', 1, 5.50, 3200.00),
    (93, 42, N'Wireless Earbuds', 'Electronics', 1, 0.20, 2499.00),
    (94, 42, N'Smartphone', 'Electronics', 1, 0.45, 18999.00),
    (95, 43, N'Wireless Earbuds', 'Electronics', 2, 0.20, 2499.00),
    (96, 43, N'Power Drill', 'Hardware', 1, 2.80, 4200.00),
    (97, 44, N'Organic Spice Box', 'Grocery', 1, 1.50, 720.00),
    (98, 44, N'Cotton Kurta Set', 'Apparel', 2, 0.60, 1299.00),
    (99, 44, N'Medicine Kit', 'Healthcare', 1, 0.80, 950.00),
    (100, 45, N'Table Lamp', 'Home', 1, 1.80, 1450.00);
INSERT INTO dbo.ShipmentItems (ItemID, ShipmentID, ItemName, Category, Quantity, UnitWeightKg, DeclaredValue)
VALUES
    (101, 45, N'Cotton Kurta Set', 'Apparel', 3, 0.60, 1299.00),
    (102, 46, N'Table Lamp', 'Home', 2, 1.80, 1450.00),
    (103, 46, N'Textbook Bundle', 'Books', 3, 2.50, 1800.00),
    (104, 47, N'Textbook Bundle', 'Books', 2, 2.50, 1800.00),
    (105, 47, N'Organic Spice Box', 'Grocery', 1, 1.50, 720.00),
    (106, 48, N'Table Lamp', 'Home', 1, 1.80, 1450.00),
    (107, 49, N'Wireless Earbuds', 'Electronics', 1, 0.20, 2499.00),
    (108, 49, N'Office Chair', 'Furniture', 1, 12.50, 7800.00),
    (109, 50, N'LED Monitor', 'Electronics', 1, 4.50, 11500.00),
    (110, 50, N'Textbook Bundle', 'Books', 1, 2.50, 1800.00),
    (111, 51, N'Table Lamp', 'Home', 1, 1.80, 1450.00),
    (112, 51, N'Running Shoes', 'Apparel', 1, 0.90, 3499.00),
    (113, 51, N'Office Chair', 'Furniture', 1, 12.50, 7800.00),
    (114, 52, N'Study Table', 'Furniture', 1, 18.00, 6500.00),
    (115, 52, N'Office Chair', 'Furniture', 1, 12.50, 7800.00),
    (116, 53, N'Running Shoes', 'Apparel', 1, 0.90, 3499.00),
    (117, 53, N'Power Drill', 'Hardware', 1, 2.80, 4200.00),
    (118, 53, N'Table Lamp', 'Home', 1, 1.80, 1450.00),
    (119, 54, N'Running Shoes', 'Apparel', 1, 0.90, 3499.00),
    (120, 54, N'Table Lamp', 'Home', 1, 1.80, 1450.00),
    (121, 54, N'Power Drill', 'Hardware', 1, 2.80, 4200.00),
    (122, 55, N'Ceramic Dinner Set', 'Home', 1, 5.50, 3200.00),
    (123, 56, N'Brake Pad Set', 'Auto Parts', 1, 3.00, 2600.00),
    (124, 56, N'Laptop', 'Electronics', 2, 2.20, 58000.00),
    (125, 56, N'Organic Spice Box', 'Grocery', 3, 1.50, 720.00),
    (126, 57, N'Textbook Bundle', 'Books', 2, 2.50, 1800.00),
    (127, 57, N'Cotton Kurta Set', 'Apparel', 3, 0.60, 1299.00),
    (128, 58, N'Table Lamp', 'Home', 1, 1.80, 1450.00),
    (129, 58, N'Running Shoes', 'Apparel', 2, 0.90, 3499.00),
    (130, 59, N'Office Chair', 'Furniture', 1, 12.50, 7800.00),
    (131, 59, N'Study Table', 'Furniture', 1, 18.00, 6500.00),
    (132, 60, N'Brake Pad Set', 'Auto Parts', 1, 3.00, 2600.00),
    (133, 60, N'Medicine Kit', 'Healthcare', 1, 0.80, 950.00),
    (134, 60, N'Wireless Earbuds', 'Electronics', 1, 0.20, 2499.00),
    (135, 61, N'Organic Spice Box', 'Grocery', 2, 1.50, 720.00),
    (136, 61, N'Power Drill', 'Hardware', 2, 2.80, 4200.00),
    (137, 61, N'Textbook Bundle', 'Books', 1, 2.50, 1800.00),
    (138, 62, N'LED Monitor', 'Electronics', 2, 4.50, 11500.00),
    (139, 63, N'Smartphone', 'Electronics', 1, 0.45, 18999.00),
    (140, 63, N'Wireless Earbuds', 'Electronics', 2, 0.20, 2499.00),
    (141, 63, N'Cotton Kurta Set', 'Apparel', 2, 0.60, 1299.00),
    (142, 64, N'LED Monitor', 'Electronics', 2, 4.50, 11500.00),
    (143, 65, N'Organic Spice Box', 'Grocery', 1, 1.50, 720.00),
    (144, 65, N'Running Shoes', 'Apparel', 1, 0.90, 3499.00),
    (145, 65, N'Office Chair', 'Furniture', 1, 12.50, 7800.00),
    (146, 66, N'Power Drill', 'Hardware', 3, 2.80, 4200.00),
    (147, 67, N'Organic Spice Box', 'Grocery', 2, 1.50, 720.00),
    (148, 67, N'Medicine Kit', 'Healthcare', 1, 0.80, 950.00),
    (149, 68, N'Medicine Kit', 'Healthcare', 2, 0.80, 950.00),
    (150, 68, N'Brake Pad Set', 'Auto Parts', 1, 3.00, 2600.00),
    (151, 68, N'Power Drill', 'Hardware', 1, 2.80, 4200.00),
    (152, 69, N'Running Shoes', 'Apparel', 1, 0.90, 3499.00),
    (153, 69, N'Medicine Kit', 'Healthcare', 1, 0.80, 950.00),
    (154, 69, N'Study Table', 'Furniture', 1, 18.00, 6500.00),
    (155, 70, N'Textbook Bundle', 'Books', 1, 2.50, 1800.00),
    (156, 70, N'Ceramic Dinner Set', 'Home', 3, 5.50, 3200.00),
    (157, 70, N'Office Chair', 'Furniture', 1, 12.50, 7800.00),
    (158, 71, N'Cotton Kurta Set', 'Apparel', 3, 0.60, 1299.00),
    (159, 71, N'Brake Pad Set', 'Auto Parts', 1, 3.00, 2600.00),
    (160, 72, N'Smartphone', 'Electronics', 2, 0.45, 18999.00),
    (161, 72, N'Brake Pad Set', 'Auto Parts', 1, 3.00, 2600.00),
    (162, 73, N'Laptop', 'Electronics', 3, 2.20, 58000.00),
    (163, 73, N'Power Drill', 'Hardware', 2, 2.80, 4200.00),
    (164, 74, N'Smartphone', 'Electronics', 2, 0.45, 18999.00),
    (165, 74, N'Power Drill', 'Hardware', 1, 2.80, 4200.00),
    (166, 75, N'Cotton Kurta Set', 'Apparel', 1, 0.60, 1299.00),
    (167, 76, N'Textbook Bundle', 'Books', 2, 2.50, 1800.00),
    (168, 76, N'Ceramic Dinner Set', 'Home', 1, 5.50, 3200.00),
    (169, 76, N'Table Lamp', 'Home', 1, 1.80, 1450.00),
    (170, 77, N'Running Shoes', 'Apparel', 3, 0.90, 3499.00),
    (171, 77, N'Brake Pad Set', 'Auto Parts', 1, 3.00, 2600.00),
    (172, 78, N'Textbook Bundle', 'Books', 3, 2.50, 1800.00),
    (173, 78, N'LED Monitor', 'Electronics', 2, 4.50, 11500.00),
    (174, 78, N'Smartphone', 'Electronics', 1, 0.45, 18999.00),
    (175, 79, N'Medicine Kit', 'Healthcare', 2, 0.80, 950.00),
    (176, 80, N'Organic Spice Box', 'Grocery', 1, 1.50, 720.00),
    (177, 81, N'Office Chair', 'Furniture', 1, 12.50, 7800.00),
    (178, 81, N'Study Table', 'Furniture', 1, 18.00, 6500.00),
    (179, 82, N'Organic Spice Box', 'Grocery', 2, 1.50, 720.00),
    (180, 82, N'Power Drill', 'Hardware', 1, 2.80, 4200.00),
    (181, 83, N'Smartphone', 'Electronics', 1, 0.45, 18999.00),
    (182, 83, N'Organic Spice Box', 'Grocery', 2, 1.50, 720.00),
    (183, 84, N'Medicine Kit', 'Healthcare', 2, 0.80, 950.00),
    (184, 84, N'Brake Pad Set', 'Auto Parts', 1, 3.00, 2600.00),
    (185, 85, N'Cotton Kurta Set', 'Apparel', 1, 0.60, 1299.00),
    (186, 85, N'Ceramic Dinner Set', 'Home', 1, 5.50, 3200.00),
    (187, 85, N'Medicine Kit', 'Healthcare', 1, 0.80, 950.00),
    (188, 86, N'Textbook Bundle', 'Books', 1, 2.50, 1800.00),
    (189, 86, N'Running Shoes', 'Apparel', 2, 0.90, 3499.00),
    (190, 86, N'Smartphone', 'Electronics', 1, 0.45, 18999.00),
    (191, 87, N'Table Lamp', 'Home', 1, 1.80, 1450.00),
    (192, 87, N'LED Monitor', 'Electronics', 1, 4.50, 11500.00),
    (193, 87, N'Study Table', 'Furniture', 1, 18.00, 6500.00),
    (194, 88, N'Table Lamp', 'Home', 2, 1.80, 1450.00),
    (195, 88, N'Ceramic Dinner Set', 'Home', 3, 5.50, 3200.00),
    (196, 88, N'LED Monitor', 'Electronics', 2, 4.50, 11500.00),
    (197, 89, N'Cotton Kurta Set', 'Apparel', 1, 0.60, 1299.00),
    (198, 89, N'Medicine Kit', 'Healthcare', 3, 0.80, 950.00),
    (199, 89, N'Table Lamp', 'Home', 2, 1.80, 1450.00),
    (200, 90, N'Ceramic Dinner Set', 'Home', 2, 5.50, 3200.00);
SET IDENTITY_INSERT dbo.ShipmentItems OFF;
GO
SET IDENTITY_INSERT dbo.TrackingEvents ON;
INSERT INTO dbo.TrackingEvents (EventID, ShipmentID, EventStatus, EventLocation, EventTime, Remarks)
VALUES
    (1, 1, 'Booked', N'Delhi', '2026-01-05T13:10:00', N'Shipment booked'),
    (2, 1, 'Picked Up', N'Delhi', '2026-01-05T17:10:00', N'Collected by delivery partner'),
    (3, 1, 'In Transit', N'Delhi', '2026-01-06T06:23:00', N'Dispatched from origin'),
    (4, 1, 'Arrived at Hub', N'Jaipur', '2026-01-07T15:25:00', N'Received at destination hub'),
    (5, 1, 'Out for Delivery', N'Jaipur', '2026-01-08T11:15:00', N'Out with delivery agent'),
    (6, 1, 'Delivered', N'Jaipur', '2026-01-08T14:15:00', N'Delivered to recipient'),
    (7, 2, 'Booked', N'Bengaluru', '2026-01-07T09:00:00', N'Shipment booked'),
    (8, 2, 'Picked Up', N'Bengaluru', '2026-01-07T12:00:00', N'Collected by delivery partner'),
    (9, 2, 'In Transit', N'Bengaluru', '2026-01-08T16:45:00', N'Dispatched from origin'),
    (10, 2, 'Arrived at Hub', N'Ahmedabad', '2026-01-11T16:37:00', N'Received at destination hub'),
    (11, 2, 'Out for Delivery', N'Ahmedabad', '2026-01-13T11:45:00', N'Out with delivery agent'),
    (12, 2, 'Delivered', N'Ahmedabad', '2026-01-13T15:45:00', N'Delivered to recipient'),
    (13, 3, 'Booked', N'Chennai', '2026-01-08T15:45:00', N'Shipment booked'),
    (14, 3, 'Picked Up', N'Chennai', '2026-01-08T16:45:00', N'Collected by delivery partner'),
    (15, 3, 'In Transit', N'Chennai', '2026-01-09T01:18:00', N'Dispatched from origin'),
    (16, 3, 'Arrived at Hub', N'Coimbatore', '2026-01-09T22:40:00', N'Received at destination hub'),
    (17, 3, 'Out for Delivery', N'Coimbatore', '2026-01-10T11:30:00', N'Out with delivery agent'),
    (18, 3, 'Delivery Attempted', N'Coimbatore', '2026-01-10T14:30:00', N'Recipient unavailable'),
    (19, 3, 'Returned', N'Chennai', '2026-01-14T14:30:00', N'Returned to origin'),
    (20, 4, 'Booked', N'Delhi', '2026-01-13T09:15:00', N'Shipment booked'),
    (21, 4, 'Picked Up', N'Delhi', '2026-01-13T13:15:00', N'Collected by delivery partner'),
    (22, 4, 'In Transit', N'Delhi', '2026-01-14T13:06:00', N'Dispatched from origin'),
    (23, 4, 'Arrived at Hub', N'Coimbatore', '2026-01-17T00:43:00', N'Received at destination hub'),
    (24, 4, 'Out for Delivery', N'Coimbatore', '2026-01-18T12:30:00', N'Out with delivery agent'),
    (25, 4, 'Delivered', N'Coimbatore', '2026-01-18T15:30:00', N'Delivered to recipient'),
    (26, 5, 'Booked', N'Mumbai', '2026-01-14T17:45:00', N'Shipment booked'),
    (27, 5, 'Picked Up', N'Mumbai', '2026-01-14T21:45:00', N'Collected by delivery partner'),
    (28, 5, 'In Transit', N'Mumbai', '2026-01-15T09:42:00', N'Dispatched from origin'),
    (29, 5, 'Arrived at Hub', N'Ahmedabad', '2026-01-16T15:34:00', N'Received at destination hub'),
    (30, 5, 'Out for Delivery', N'Ahmedabad', '2026-01-17T09:30:00', N'Out with delivery agent'),
    (31, 5, 'Delivered', N'Ahmedabad', '2026-01-17T14:30:00', N'Delivered to recipient'),
    (32, 6, 'Booked', N'Chennai', '2026-01-24T17:00:00', N'Shipment booked'),
    (33, 6, 'Picked Up', N'Chennai', '2026-01-24T20:00:00', N'Collected by delivery partner'),
    (34, 6, 'In Transit', N'Chennai', '2026-01-24T22:51:00', N'Dispatched from origin'),
    (35, 6, 'Arrived at Hub', N'Mumbai', '2026-01-25T05:58:00', N'Received at destination hub'),
    (36, 6, 'Out for Delivery', N'Mumbai', '2026-01-25T10:15:00', N'Out with delivery agent'),
    (37, 6, 'Delivered', N'Mumbai', '2026-01-25T13:15:00', N'Delivered to recipient'),
    (38, 7, 'Booked', N'Chennai', '2026-02-02T08:45:00', N'Shipment booked'),
    (39, 7, 'Cancelled', N'Chennai', '2026-02-02T09:45:00', N'Cancelled by customer'),
    (40, 8, 'Booked', N'Hyderabad', '2026-02-08T11:15:00', N'Shipment booked'),
    (41, 8, 'Picked Up', N'Hyderabad', '2026-02-08T13:15:00', N'Collected by delivery partner'),
    (42, 8, 'In Transit', N'Hyderabad', '2026-02-09T22:57:00', N'Dispatched from origin'),
    (43, 8, 'Arrived at Hub', N'Kochi', '2026-02-13T11:12:00', N'Received at destination hub'),
    (44, 8, 'Out for Delivery', N'Kochi', '2026-02-15T13:45:00', N'Out with delivery agent'),
    (45, 8, 'Delivered', N'Kochi', '2026-02-15T18:45:00', N'Delivered to recipient'),
    (46, 9, 'Booked', N'Mumbai', '2026-02-14T10:00:00', N'Shipment booked'),
    (47, 9, 'Picked Up', N'Mumbai', '2026-02-14T12:00:00', N'Collected by delivery partner'),
    (48, 9, 'In Transit', N'Mumbai', '2026-02-14T16:33:00', N'Dispatched from origin'),
    (49, 9, 'Arrived at Hub', N'Kolkata', '2026-02-15T03:55:00', N'Received at destination hub'),
    (50, 9, 'Out for Delivery', N'Kolkata', '2026-02-15T10:45:00', N'Out with delivery agent'),
    (51, 9, 'Delivered', N'Kolkata', '2026-02-15T15:45:00', N'Delivered to recipient'),
    (52, 10, 'Booked', N'Bengaluru', '2026-02-16T15:00:00', N'Shipment booked'),
    (53, 10, 'Picked Up', N'Bengaluru', '2026-02-16T19:00:00', N'Collected by delivery partner'),
    (54, 10, 'In Transit', N'Bengaluru', '2026-02-17T03:09:00', N'Dispatched from origin'),
    (55, 10, 'Arrived at Hub', N'Jaipur', '2026-02-17T23:31:00', N'Received at destination hub'),
    (56, 10, 'Out for Delivery', N'Jaipur', '2026-02-18T11:45:00', N'Out with delivery agent'),
    (57, 10, 'Delivery Attempted', N'Jaipur', '2026-02-18T16:45:00', N'Recipient unavailable'),
    (58, 10, 'Returned', N'Bengaluru', '2026-02-22T16:45:00', N'Returned to origin'),
    (59, 11, 'Booked', N'Mumbai', '2026-02-23T08:30:00', N'Shipment booked'),
    (60, 11, 'Picked Up', N'Mumbai', '2026-02-23T09:30:00', N'Collected by delivery partner'),
    (61, 11, 'In Transit', N'Mumbai', '2026-02-24T09:33:00', N'Dispatched from origin'),
    (62, 11, 'Arrived at Hub', N'Hyderabad', '2026-02-26T21:40:00', N'Received at destination hub'),
    (63, 11, 'Out for Delivery', N'Hyderabad', '2026-02-28T09:45:00', N'Out with delivery agent'),
    (64, 11, 'Delivered', N'Hyderabad', '2026-02-28T12:45:00', N'Delivered to recipient'),
    (65, 12, 'Booked', N'Delhi', '2026-02-27T16:10:00', N'Shipment booked'),
    (66, 12, 'Picked Up', N'Delhi', '2026-02-27T18:10:00', N'Collected by delivery partner'),
    (67, 12, 'In Transit', N'Delhi', '2026-02-28T06:26:00', N'Dispatched from origin'),
    (68, 12, 'Arrived at Hub', N'Ahmedabad', '2026-03-01T13:06:00', N'Received at destination hub'),
    (69, 12, 'Out for Delivery', N'Ahmedabad', '2026-03-02T07:30:00', N'Out with delivery agent'),
    (70, 12, 'Delivered', N'Ahmedabad', '2026-03-02T12:30:00', N'Delivered to recipient'),
    (71, 13, 'Booked', N'Mumbai', '2026-03-12T18:15:00', N'Shipment booked'),
    (72, 13, 'Picked Up', N'Mumbai', '2026-03-12T21:15:00', N'Collected by delivery partner'),
    (73, 13, 'In Transit', N'Mumbai', '2026-03-13T01:06:00', N'Dispatched from origin'),
    (74, 13, 'Arrived at Hub', N'Kochi', '2026-03-13T10:43:00', N'Received at destination hub'),
    (75, 13, 'Out for Delivery', N'Kochi', '2026-03-13T16:30:00', N'Out with delivery agent'),
    (76, 13, 'Delivered', N'Kochi', '2026-03-13T19:30:00', N'Delivered to recipient'),
    (77, 14, 'Booked', N'Mumbai', '2026-03-13T12:00:00', N'Shipment booked'),
    (78, 14, 'Picked Up', N'Mumbai', '2026-03-13T13:00:00', N'Collected by delivery partner'),
    (79, 14, 'In Transit', N'Mumbai', '2026-03-15T07:18:00', N'Dispatched from origin'),
    (80, 14, 'Arrived at Hub', N'Pune', '2026-03-19T17:03:00', N'Received at destination hub'),
    (81, 14, 'Out for Delivery', N'Pune', '2026-03-22T08:30:00', N'Out with delivery agent'),
    (82, 14, 'Delivered', N'Pune', '2026-03-22T13:30:00', N'Delivered to recipient'),
    (83, 15, 'Booked', N'Hyderabad', '2026-03-23T13:10:00', N'Shipment booked'),
    (84, 15, 'Picked Up', N'Hyderabad', '2026-03-23T16:10:00', N'Collected by delivery partner'),
    (85, 15, 'In Transit', N'Hyderabad', '2026-03-23T20:23:00', N'Dispatched from origin'),
    (86, 15, 'Arrived at Hub', N'Lucknow', '2026-03-24T06:55:00', N'Received at destination hub'),
    (87, 15, 'Out for Delivery', N'Lucknow', '2026-03-24T13:15:00', N'Out with delivery agent'),
    (88, 15, 'Delivered', N'Lucknow', '2026-03-24T18:15:00', N'Delivered to recipient'),
    (89, 16, 'Booked', N'Mumbai', '2026-03-24T11:15:00', N'Shipment booked'),
    (90, 16, 'Picked Up', N'Mumbai', '2026-03-24T12:15:00', N'Collected by delivery partner'),
    (91, 16, 'In Transit', N'Mumbai', '2026-03-25T12:42:00', N'Dispatched from origin'),
    (92, 16, 'Arrived at Hub', N'Pune', '2026-03-28T01:49:00', N'Received at destination hub'),
    (93, 16, 'Out for Delivery', N'Pune', '2026-03-29T14:30:00', N'Out with delivery agent'),
    (94, 16, 'Delivered', N'Pune', '2026-03-29T18:30:00', N'Delivered to recipient'),
    (95, 17, 'Booked', N'Chennai', '2026-03-25T08:45:00', N'Shipment booked'),
    (96, 17, 'Picked Up', N'Chennai', '2026-03-25T09:45:00', N'Collected by delivery partner'),
    (97, 17, 'In Transit', N'Chennai', '2026-03-25T15:57:00', N'Dispatched from origin'),
    (98, 17, 'Arrived at Hub', N'Kochi', '2026-03-26T07:27:00', N'Received at destination hub'),
    (99, 17, 'Out for Delivery', N'Kochi', '2026-03-26T16:45:00', N'Out with delivery agent'),
    (100, 17, 'Delivered', N'Kochi', '2026-03-26T19:45:00', N'Delivered to recipient');
INSERT INTO dbo.TrackingEvents (EventID, ShipmentID, EventStatus, EventLocation, EventTime, Remarks)
VALUES
    (101, 18, 'Booked', N'Mumbai', '2026-03-25T15:00:00', N'Shipment booked'),
    (102, 18, 'Picked Up', N'Mumbai', '2026-03-25T16:00:00', N'Collected by delivery partner'),
    (103, 18, 'In Transit', N'Mumbai', '2026-03-26T05:18:00', N'Dispatched from origin'),
    (104, 18, 'Arrived at Hub', N'Kochi', '2026-03-27T14:33:00', N'Received at destination hub'),
    (105, 18, 'Out for Delivery', N'Kochi', '2026-03-28T10:30:00', N'Out with delivery agent'),
    (106, 18, 'Delivered', N'Kochi', '2026-03-28T15:30:00', N'Delivered to recipient'),
    (107, 19, 'Booked', N'Mumbai', '2026-04-07T12:30:00', N'Shipment booked'),
    (108, 19, 'Picked Up', N'Mumbai', '2026-04-07T13:30:00', N'Collected by delivery partner'),
    (109, 19, 'In Transit', N'Mumbai', '2026-04-08T03:30:00', N'Dispatched from origin'),
    (110, 19, 'Arrived at Hub', N'Delhi', '2026-04-09T14:30:00', N'Received at destination hub'),
    (111, 19, 'Out for Delivery', N'Delhi', '2026-04-10T11:30:00', N'Out with delivery agent'),
    (112, 19, 'Delivered', N'Delhi', '2026-04-10T14:30:00', N'Delivered to recipient'),
    (113, 20, 'Booked', N'Kolkata', '2026-04-11T09:00:00', N'Shipment booked'),
    (114, 20, 'Picked Up', N'Kolkata', '2026-04-11T10:00:00', N'Collected by delivery partner'),
    (115, 20, 'In Transit', N'Kolkata', '2026-04-11T20:36:00', N'Dispatched from origin'),
    (116, 20, 'Arrived at Hub', N'Kochi', '2026-04-12T23:06:00', N'Received at destination hub'),
    (117, 20, 'Out for Delivery', N'Kochi', '2026-04-13T15:00:00', N'Out with delivery agent'),
    (118, 20, 'Delivered', N'Kochi', '2026-04-13T19:00:00', N'Delivered to recipient'),
    (119, 21, 'Booked', N'Mumbai', '2026-04-12T11:45:00', N'Shipment booked'),
    (120, 21, 'Picked Up', N'Mumbai', '2026-04-12T15:45:00', N'Collected by delivery partner'),
    (121, 21, 'In Transit', N'Mumbai', '2026-04-14T01:09:00', N'Dispatched from origin'),
    (122, 21, 'Arrived at Hub', N'Jaipur', '2026-04-17T12:39:00', N'Received at destination hub'),
    (123, 21, 'Out for Delivery', N'Jaipur', '2026-04-19T14:45:00', N'Out with delivery agent'),
    (124, 21, 'Delivered', N'Jaipur', '2026-04-19T18:45:00', N'Delivered to recipient'),
    (125, 22, 'Booked', N'Bengaluru', '2026-04-16T12:30:00', N'Shipment booked'),
    (126, 22, 'Picked Up', N'Bengaluru', '2026-04-16T14:30:00', N'Collected by delivery partner'),
    (127, 23, 'Booked', N'Delhi', '2026-04-21T13:10:00', N'Shipment booked'),
    (128, 23, 'Picked Up', N'Delhi', '2026-04-21T14:10:00', N'Collected by delivery partner'),
    (129, 23, 'In Transit', N'Delhi', '2026-04-22T18:20:00', N'Dispatched from origin'),
    (130, 23, 'Arrived at Hub', N'Bengaluru', '2026-04-25T16:45:00', N'Received at destination hub'),
    (131, 23, 'Out for Delivery', N'Bengaluru', '2026-04-27T11:00:00', N'Out with delivery agent'),
    (132, 23, 'Delivered', N'Bengaluru', '2026-04-27T14:00:00', N'Delivered to recipient'),
    (133, 24, 'Booked', N'Mumbai', '2026-04-23T16:10:00', N'Shipment booked'),
    (134, 24, 'Picked Up', N'Mumbai', '2026-04-23T19:10:00', N'Collected by delivery partner'),
    (135, 24, 'In Transit', N'Mumbai', '2026-04-23T21:41:00', N'Dispatched from origin'),
    (136, 24, 'Arrived at Hub', N'Delhi', '2026-04-24T03:58:00', N'Received at destination hub'),
    (137, 24, 'Out for Delivery', N'Delhi', '2026-04-24T07:45:00', N'Out with delivery agent'),
    (138, 24, 'Delivered', N'Delhi', '2026-04-24T12:45:00', N'Delivered to recipient'),
    (139, 25, 'Booked', N'Chennai', '2026-04-25T08:45:00', N'Shipment booked'),
    (140, 25, 'Picked Up', N'Chennai', '2026-04-25T12:45:00', N'Collected by delivery partner'),
    (141, 25, 'In Transit', N'Chennai', '2026-04-25T22:09:00', N'Dispatched from origin'),
    (142, 25, 'Arrived at Hub', N'Mumbai', '2026-04-26T21:39:00', N'Received at destination hub'),
    (143, 25, 'Out for Delivery', N'Mumbai', '2026-04-27T11:45:00', N'Out with delivery agent'),
    (144, 25, 'Delivered', N'Mumbai', '2026-04-27T14:45:00', N'Delivered to recipient'),
    (145, 26, 'Booked', N'Bengaluru', '2026-04-29T09:15:00', N'Shipment booked'),
    (146, 26, 'Picked Up', N'Bengaluru', '2026-04-29T13:15:00', N'Collected by delivery partner'),
    (147, 26, 'In Transit', N'Bengaluru', '2026-04-30T17:48:00', N'Dispatched from origin'),
    (148, 26, 'Arrived at Hub', N'Coimbatore', '2026-05-03T17:10:00', N'Received at destination hub'),
    (149, 26, 'Out for Delivery', N'Coimbatore', '2026-05-05T12:00:00', N'Out with delivery agent'),
    (150, 26, 'Delivered', N'Coimbatore', '2026-05-05T17:00:00', N'Delivered to recipient'),
    (151, 27, 'Booked', N'Hyderabad', '2026-05-01T09:00:00', N'Shipment booked'),
    (152, 27, 'Picked Up', N'Hyderabad', '2026-05-01T11:00:00', N'Collected by delivery partner'),
    (153, 27, 'In Transit', N'Hyderabad', '2026-05-03T05:36:00', N'Dispatched from origin'),
    (154, 27, 'Arrived at Hub', N'Coimbatore', '2026-05-07T16:06:00', N'Received at destination hub'),
    (155, 27, 'Out for Delivery', N'Coimbatore', '2026-05-10T08:00:00', N'Out with delivery agent'),
    (156, 27, 'Delivered', N'Coimbatore', '2026-05-10T13:00:00', N'Delivered to recipient'),
    (157, 28, 'Booked', N'Chennai', '2026-05-01T17:10:00', N'Shipment booked'),
    (158, 28, 'Picked Up', N'Chennai', '2026-05-01T19:10:00', N'Collected by delivery partner'),
    (159, 28, 'In Transit', N'Chennai', '2026-05-02T12:53:00', N'Dispatched from origin'),
    (160, 28, 'Arrived at Hub', N'Delhi', '2026-05-04T09:10:00', N'Received at destination hub'),
    (161, 28, 'Out for Delivery', N'Delhi', '2026-05-05T11:45:00', N'Out with delivery agent'),
    (162, 28, 'Delivered', N'Delhi', '2026-05-05T15:45:00', N'Delivered to recipient'),
    (163, 29, 'Booked', N'Hyderabad', '2026-05-05T10:30:00', N'Shipment booked'),
    (164, 29, 'Picked Up', N'Hyderabad', '2026-05-05T14:30:00', N'Collected by delivery partner'),
    (165, 29, 'In Transit', N'Hyderabad', '2026-05-05T18:33:00', N'Dispatched from origin'),
    (166, 29, 'Arrived at Hub', N'Chennai', '2026-05-06T04:40:00', N'Received at destination hub'),
    (167, 29, 'Out for Delivery', N'Chennai', '2026-05-06T10:45:00', N'Out with delivery agent'),
    (168, 29, 'Delivered', N'Chennai', '2026-05-06T14:45:00', N'Delivered to recipient'),
    (169, 30, 'Booked', N'Hyderabad', '2026-05-05T12:30:00', N'Shipment booked'),
    (170, 30, 'Picked Up', N'Hyderabad', '2026-05-05T16:30:00', N'Collected by delivery partner'),
    (171, 30, 'In Transit', N'Hyderabad', '2026-05-06T11:27:00', N'Dispatched from origin'),
    (172, 30, 'Arrived at Hub', N'Chennai', '2026-05-08T10:49:00', N'Received at destination hub'),
    (173, 30, 'Out for Delivery', N'Chennai', '2026-05-09T15:15:00', N'Out with delivery agent'),
    (174, 30, 'Delivered', N'Chennai', '2026-05-09T18:15:00', N'Delivered to recipient'),
    (175, 31, 'Booked', N'Mumbai', '2026-05-06T12:30:00', N'Shipment booked'),
    (176, 31, 'Picked Up', N'Mumbai', '2026-05-06T16:30:00', N'Collected by delivery partner'),
    (177, 31, 'In Transit', N'Mumbai', '2026-05-06T19:54:00', N'Dispatched from origin'),
    (178, 31, 'Arrived at Hub', N'Kochi', '2026-05-07T04:24:00', N'Received at destination hub'),
    (179, 31, 'Out for Delivery', N'Kochi', '2026-05-07T09:30:00', N'Out with delivery agent'),
    (180, 31, 'Delivered', N'Kochi', '2026-05-07T13:30:00', N'Delivered to recipient'),
    (181, 32, 'Booked', N'Mumbai', '2026-05-07T17:00:00', N'Shipment booked'),
    (182, 32, 'Picked Up', N'Mumbai', '2026-05-07T19:00:00', N'Collected by delivery partner'),
    (183, 32, 'In Transit', N'Mumbai', '2026-05-07T21:45:00', N'Dispatched from origin'),
    (184, 32, 'Arrived at Hub', N'Pune', '2026-05-08T04:37:00', N'Received at destination hub'),
    (185, 32, 'Out for Delivery', N'Pune', '2026-05-08T08:45:00', N'Out with delivery agent'),
    (186, 32, 'Delivered', N'Pune', '2026-05-08T13:45:00', N'Delivered to recipient'),
    (187, 33, 'Booked', N'Chennai', '2026-05-08T15:30:00', N'Shipment booked'),
    (188, 33, 'Picked Up', N'Chennai', '2026-05-08T17:30:00', N'Collected by delivery partner'),
    (189, 33, 'In Transit', N'Chennai', '2026-05-08T21:21:00', N'Dispatched from origin'),
    (190, 33, 'Arrived at Hub', N'Mumbai', '2026-05-09T06:58:00', N'Received at destination hub'),
    (191, 33, 'Out for Delivery', N'Mumbai', '2026-05-09T12:45:00', N'Out with delivery agent'),
    (192, 33, 'Delivered', N'Mumbai', '2026-05-09T15:45:00', N'Delivered to recipient'),
    (193, 34, 'Booked', N'Hyderabad', '2026-05-10T17:45:00', N'Shipment booked'),
    (194, 34, 'Picked Up', N'Hyderabad', '2026-05-10T20:45:00', N'Collected by delivery partner'),
    (195, 34, 'In Transit', N'Hyderabad', '2026-05-11T09:45:00', N'Dispatched from origin'),
    (196, 34, 'Arrived at Hub', N'Jaipur', '2026-05-12T18:15:00', N'Received at destination hub'),
    (197, 34, 'Out for Delivery', N'Jaipur', '2026-05-13T13:45:00', N'Out with delivery agent'),
    (198, 34, 'Delivered', N'Jaipur', '2026-05-13T16:45:00', N'Delivered to recipient'),
    (199, 35, 'Booked', N'Chennai', '2026-05-11T09:30:00', N'Shipment booked'),
    (200, 35, 'Picked Up', N'Chennai', '2026-05-11T11:30:00', N'Collected by delivery partner');
INSERT INTO dbo.TrackingEvents (EventID, ShipmentID, EventStatus, EventLocation, EventTime, Remarks)
VALUES
    (201, 35, 'In Transit', N'Chennai', '2026-05-12T06:30:00', N'Dispatched from origin'),
    (202, 35, 'Arrived at Hub', N'Bengaluru', '2026-05-14T06:00:00', N'Received at destination hub'),
    (203, 35, 'Out for Delivery', N'Bengaluru', '2026-05-15T10:30:00', N'Out with delivery agent'),
    (204, 35, 'Delivered', N'Bengaluru', '2026-05-15T15:30:00', N'Delivered to recipient'),
    (205, 36, 'Booked', N'Mumbai', '2026-05-12T08:00:00', N'Shipment booked'),
    (206, 36, 'Picked Up', N'Mumbai', '2026-05-12T10:00:00', N'Collected by delivery partner'),
    (207, 36, 'In Transit', N'Mumbai', '2026-05-13T19:27:00', N'Dispatched from origin'),
    (208, 36, 'Arrived at Hub', N'Hyderabad', '2026-05-17T07:04:00', N'Received at destination hub'),
    (209, 36, 'Out for Delivery', N'Hyderabad', '2026-05-19T09:15:00', N'Out with delivery agent'),
    (210, 36, 'Delivered', N'Hyderabad', '2026-05-19T14:15:00', N'Delivered to recipient'),
    (211, 37, 'Booked', N'Delhi', '2026-05-17T11:15:00', N'Shipment booked'),
    (212, 37, 'Picked Up', N'Delhi', '2026-05-17T15:15:00', N'Collected by delivery partner'),
    (213, 37, 'In Transit', N'Delhi', '2026-05-17T19:48:00', N'Dispatched from origin'),
    (214, 37, 'Arrived at Hub', N'Mumbai', '2026-05-18T07:10:00', N'Received at destination hub'),
    (215, 37, 'Out for Delivery', N'Mumbai', '2026-05-18T14:00:00', N'Out with delivery agent'),
    (216, 37, 'Delivered', N'Mumbai', '2026-05-18T17:00:00', N'Delivered to recipient'),
    (217, 38, 'Booked', N'Hyderabad', '2026-05-18T10:30:00', N'Shipment booked'),
    (218, 38, 'Cancelled', N'Hyderabad', '2026-05-18T11:30:00', N'Cancelled by customer'),
    (219, 39, 'Booked', N'Chennai', '2026-05-18T16:10:00', N'Shipment booked'),
    (220, 39, 'Picked Up', N'Chennai', '2026-05-18T20:10:00', N'Collected by delivery partner'),
    (221, 39, 'In Transit', N'Chennai', '2026-05-19T23:32:00', N'Dispatched from origin'),
    (222, 39, 'Arrived at Hub', N'Coimbatore', '2026-05-22T19:57:00', N'Received at destination hub'),
    (223, 39, 'Out for Delivery', N'Coimbatore', '2026-05-24T13:00:00', N'Out with delivery agent'),
    (224, 39, 'Delivered', N'Coimbatore', '2026-05-24T18:00:00', N'Delivered to recipient'),
    (225, 40, 'Booked', N'Bengaluru', '2026-05-19T10:15:00', N'Shipment booked'),
    (226, 40, 'Picked Up', N'Bengaluru', '2026-05-19T11:15:00', N'Collected by delivery partner'),
    (227, 40, 'In Transit', N'Bengaluru', '2026-05-20T20:39:00', N'Dispatched from origin'),
    (228, 40, 'Arrived at Hub', N'Ahmedabad', '2026-05-24T08:09:00', N'Received at destination hub'),
    (229, 40, 'Out for Delivery', N'Ahmedabad', '2026-05-26T10:15:00', N'Out with delivery agent'),
    (230, 40, 'Delivered', N'Ahmedabad', '2026-05-26T13:15:00', N'Delivered to recipient'),
    (231, 41, 'Booked', N'Kolkata', '2026-05-19T15:15:00', N'Shipment booked'),
    (232, 41, 'Picked Up', N'Kolkata', '2026-05-19T17:15:00', N'Collected by delivery partner'),
    (233, 41, 'In Transit', N'Kolkata', '2026-05-20T06:30:00', N'Dispatched from origin'),
    (234, 41, 'Arrived at Hub', N'Jaipur', '2026-05-21T15:37:00', N'Received at destination hub'),
    (235, 41, 'Out for Delivery', N'Jaipur', '2026-05-22T11:30:00', N'Out with delivery agent'),
    (236, 41, 'Delivered', N'Jaipur', '2026-05-22T14:30:00', N'Delivered to recipient'),
    (237, 42, 'Booked', N'Chennai', '2026-05-19T16:30:00', N'Shipment booked'),
    (238, 42, 'Picked Up', N'Chennai', '2026-05-19T18:30:00', N'Collected by delivery partner'),
    (239, 42, 'In Transit', N'Chennai', '2026-05-20T11:45:00', N'Dispatched from origin'),
    (240, 42, 'Arrived at Hub', N'Hyderabad', '2026-05-22T06:52:00', N'Received at destination hub'),
    (241, 42, 'Out for Delivery', N'Hyderabad', '2026-05-23T08:45:00', N'Out with delivery agent'),
    (242, 42, 'Delivered', N'Hyderabad', '2026-05-23T13:45:00', N'Delivered to recipient'),
    (243, 43, 'Booked', N'Delhi', '2026-05-19T16:45:00', N'Shipment booked'),
    (244, 43, 'Picked Up', N'Delhi', '2026-05-19T18:45:00', N'Collected by delivery partner'),
    (245, 43, 'In Transit', N'Delhi', '2026-05-19T21:54:00', N'Dispatched from origin'),
    (246, 43, 'Arrived at Hub', N'Bengaluru', '2026-05-20T05:46:00', N'Received at destination hub'),
    (247, 43, 'Out for Delivery', N'Bengaluru', '2026-05-20T10:30:00', N'Out with delivery agent'),
    (248, 43, 'Delivered', N'Bengaluru', '2026-05-20T13:30:00', N'Delivered to recipient'),
    (249, 44, 'Booked', N'Mumbai', '2026-05-23T12:45:00', N'Shipment booked'),
    (250, 44, 'Picked Up', N'Mumbai', '2026-05-23T16:45:00', N'Collected by delivery partner'),
    (251, 44, 'In Transit', N'Mumbai', '2026-05-24T06:21:00', N'Dispatched from origin'),
    (252, 44, 'Arrived at Hub', N'Lucknow', '2026-05-25T16:21:00', N'Received at destination hub'),
    (253, 44, 'Out for Delivery', N'Lucknow', '2026-05-26T12:45:00', N'Out with delivery agent'),
    (254, 44, 'Delivered', N'Lucknow', '2026-05-26T15:45:00', N'Delivered to recipient'),
    (255, 45, 'Booked', N'Hyderabad', '2026-05-29T10:30:00', N'Shipment booked'),
    (256, 45, 'Picked Up', N'Hyderabad', '2026-05-29T12:30:00', N'Collected by delivery partner'),
    (257, 45, 'In Transit', N'Hyderabad', '2026-05-30T06:54:00', N'Dispatched from origin'),
    (258, 45, 'Arrived at Hub', N'Bengaluru', '2026-06-01T04:54:00', N'Received at destination hub'),
    (259, 45, 'Out for Delivery', N'Bengaluru', '2026-06-02T08:30:00', N'Out with delivery agent'),
    (260, 45, 'Delivered', N'Bengaluru', '2026-06-02T13:30:00', N'Delivered to recipient'),
    (261, 46, 'Booked', N'Mumbai', '2026-06-06T18:00:00', N'Shipment booked'),
    (262, 46, 'Picked Up', N'Mumbai', '2026-06-06T22:00:00', N'Collected by delivery partner'),
    (263, 46, 'In Transit', N'Mumbai', '2026-06-07T20:03:00', N'Dispatched from origin'),
    (264, 46, 'Arrived at Hub', N'Jaipur', '2026-06-10T03:10:00', N'Received at destination hub'),
    (265, 46, 'Out for Delivery', N'Jaipur', '2026-06-11T12:15:00', N'Out with delivery agent'),
    (266, 46, 'Delivered', N'Jaipur', '2026-06-11T15:15:00', N'Delivered to recipient'),
    (267, 47, 'Booked', N'Hyderabad', '2026-06-10T11:00:00', N'Shipment booked'),
    (268, 47, 'Picked Up', N'Hyderabad', '2026-06-10T13:00:00', N'Collected by delivery partner'),
    (269, 47, 'In Transit', N'Hyderabad', '2026-06-11T22:24:00', N'Dispatched from origin'),
    (270, 47, 'Arrived at Hub', N'Lucknow', '2026-06-15T09:54:00', N'Received at destination hub'),
    (271, 47, 'Out for Delivery', N'Lucknow', '2026-06-17T12:00:00', N'Out with delivery agent'),
    (272, 47, 'Delivered', N'Lucknow', '2026-06-17T16:00:00', N'Delivered to recipient'),
    (273, 48, 'Booked', N'Delhi', '2026-06-22T09:45:00', N'Shipment booked'),
    (274, 48, 'Picked Up', N'Delhi', '2026-06-22T13:45:00', N'Collected by delivery partner'),
    (275, 48, 'In Transit', N'Delhi', '2026-06-23T13:21:00', N'Dispatched from origin'),
    (276, 48, 'Arrived at Hub', N'Lucknow', '2026-06-26T00:21:00', N'Received at destination hub'),
    (277, 48, 'Out for Delivery', N'Lucknow', '2026-06-27T11:45:00', N'Out with delivery agent'),
    (278, 48, 'Delivery Attempted', N'Lucknow', '2026-06-27T15:45:00', N'Recipient unavailable'),
    (279, 48, 'Returned', N'Delhi', '2026-06-30T15:45:00', N'Returned to origin'),
    (280, 49, 'Booked', N'Mumbai', '2026-06-26T09:10:00', N'Shipment booked'),
    (281, 49, 'Picked Up', N'Mumbai', '2026-06-26T10:10:00', N'Collected by delivery partner'),
    (282, 49, 'In Transit', N'Mumbai', '2026-06-26T15:23:00', N'Dispatched from origin'),
    (283, 49, 'Arrived at Hub', N'Lucknow', '2026-06-27T04:25:00', N'Received at destination hub'),
    (284, 49, 'Out for Delivery', N'Lucknow', '2026-06-27T12:15:00', N'Out with delivery agent'),
    (285, 49, 'Delivered', N'Lucknow', '2026-06-27T16:15:00', N'Delivered to recipient'),
    (286, 50, 'Booked', N'Mumbai', '2026-07-14T15:45:00', N'Shipment booked'),
    (287, 50, 'Picked Up', N'Mumbai', '2026-07-14T16:45:00', N'Collected by delivery partner'),
    (288, 50, 'In Transit', N'Mumbai', '2026-07-15T01:36:00', N'Dispatched from origin'),
    (289, 50, 'Arrived at Hub', N'Pune', '2026-07-15T23:43:00', N'Received at destination hub'),
    (290, 50, 'Out for Delivery', N'Pune', '2026-07-16T13:00:00', N'Out with delivery agent'),
    (291, 50, 'Delivered', N'Pune', '2026-07-16T17:00:00', N'Delivered to recipient'),
    (292, 51, 'Booked', N'Chennai', '2026-07-17T08:30:00', N'Shipment booked'),
    (293, 51, 'Picked Up', N'Chennai', '2026-07-17T09:30:00', N'Collected by delivery partner'),
    (294, 51, 'In Transit', N'Chennai', '2026-07-18T00:54:00', N'Dispatched from origin'),
    (295, 51, 'Arrived at Hub', N'Kolkata', '2026-07-19T15:24:00', N'Received at destination hub'),
    (296, 51, 'Out for Delivery', N'Kolkata', '2026-07-20T14:30:00', N'Out with delivery agent'),
    (297, 51, 'Delivered', N'Kolkata', '2026-07-20T18:30:00', N'Delivered to recipient'),
    (298, 52, 'Booked', N'Chennai', '2026-07-28T08:10:00', N'Shipment booked'),
    (299, 52, 'Picked Up', N'Chennai', '2026-07-28T10:10:00', N'Collected by delivery partner'),
    (300, 52, 'In Transit', N'Chennai', '2026-07-29T20:14:00', N'Dispatched from origin');
INSERT INTO dbo.TrackingEvents (EventID, ShipmentID, EventStatus, EventLocation, EventTime, Remarks)
VALUES
    (301, 52, 'Arrived at Hub', N'Ahmedabad', '2026-08-02T09:24:00', N'Received at destination hub'),
    (302, 52, 'Out for Delivery', N'Ahmedabad', '2026-08-04T12:30:00', N'Out with delivery agent'),
    (303, 52, 'Delivered', N'Ahmedabad', '2026-08-04T16:30:00', N'Delivered to recipient'),
    (304, 53, 'Booked', N'Hyderabad', '2026-07-29T09:45:00', N'Shipment booked'),
    (305, 53, 'Picked Up', N'Hyderabad', '2026-07-29T13:45:00', N'Collected by delivery partner'),
    (306, 53, 'In Transit', N'Hyderabad', '2026-07-31T03:21:00', N'Dispatched from origin'),
    (307, 53, 'Arrived at Hub', N'Jaipur', '2026-08-04T01:21:00', N'Received at destination hub'),
    (308, 53, 'Out for Delivery', N'Jaipur', '2026-08-06T09:45:00', N'Out with delivery agent'),
    (309, 53, 'Delivered', N'Jaipur', '2026-08-06T14:45:00', N'Delivered to recipient'),
    (310, 54, 'Booked', N'Mumbai', '2026-08-02T15:00:00', N'Shipment booked'),
    (311, 54, 'Picked Up', N'Mumbai', '2026-08-02T19:00:00', N'Collected by delivery partner'),
    (312, 54, 'In Transit', N'Mumbai', '2026-08-02T22:45:00', N'Dispatched from origin'),
    (313, 54, 'Arrived at Hub', N'Delhi', '2026-08-03T08:07:00', N'Received at destination hub'),
    (314, 54, 'Out for Delivery', N'Delhi', '2026-08-03T13:45:00', N'Out with delivery agent'),
    (315, 54, 'Delivered', N'Delhi', '2026-08-03T16:45:00', N'Delivered to recipient'),
    (316, 55, 'Booked', N'Bengaluru', '2026-08-06T18:45:00', N'Shipment booked'),
    (317, 55, 'Picked Up', N'Bengaluru', '2026-08-06T21:45:00', N'Collected by delivery partner'),
    (318, 55, 'In Transit', N'Bengaluru', '2026-08-07T01:03:00', N'Dispatched from origin'),
    (319, 55, 'Arrived at Hub', N'Coimbatore', '2026-08-07T09:18:00', N'Received at destination hub'),
    (320, 55, 'Out for Delivery', N'Coimbatore', '2026-08-07T14:15:00', N'Out with delivery agent'),
    (321, 55, 'Delivered', N'Coimbatore', '2026-08-07T19:15:00', N'Delivered to recipient'),
    (322, 56, 'Booked', N'Kolkata', '2026-08-08T11:45:00', N'Shipment booked'),
    (323, 56, 'Picked Up', N'Kolkata', '2026-08-08T15:45:00', N'Collected by delivery partner'),
    (324, 56, 'In Transit', N'Kolkata', '2026-08-09T10:21:00', N'Dispatched from origin'),
    (325, 56, 'Arrived at Hub', N'Coimbatore', '2026-08-11T08:51:00', N'Received at destination hub'),
    (326, 56, 'Out for Delivery', N'Coimbatore', '2026-08-12T12:45:00', N'Out with delivery agent'),
    (327, 56, 'Delivery Attempted', N'Coimbatore', '2026-08-12T16:45:00', N'Recipient unavailable'),
    (328, 56, 'Returned', N'Kolkata', '2026-08-16T16:45:00', N'Returned to origin'),
    (329, 57, 'Booked', N'Mumbai', '2026-08-08T12:00:00', N'Shipment booked'),
    (330, 57, 'Picked Up', N'Mumbai', '2026-08-08T15:00:00', N'Collected by delivery partner'),
    (331, 57, 'In Transit', N'Mumbai', '2026-08-09T13:54:00', N'Dispatched from origin'),
    (332, 58, 'Booked', N'Chennai', '2026-08-08T16:30:00', N'Shipment booked'),
    (333, 58, 'Picked Up', N'Chennai', '2026-08-08T17:30:00', N'Collected by delivery partner'),
    (334, 58, 'In Transit', N'Chennai', '2026-08-09T07:18:00', N'Dispatched from origin'),
    (335, 58, 'Arrived at Hub', N'Lucknow', '2026-08-10T17:48:00', N'Received at destination hub'),
    (336, 58, 'Out for Delivery', N'Lucknow', '2026-08-11T14:30:00', N'Out with delivery agent'),
    (337, 58, 'Delivered', N'Lucknow', '2026-08-11T18:30:00', N'Delivered to recipient'),
    (338, 59, 'Booked', N'Chennai', '2026-08-12T13:30:00', N'Shipment booked'),
    (339, 59, 'Picked Up', N'Chennai', '2026-08-12T15:30:00', N'Collected by delivery partner'),
    (340, 59, 'In Transit', N'Chennai', '2026-08-14T04:18:00', N'Dispatched from origin'),
    (341, 59, 'Arrived at Hub', N'Hyderabad', '2026-08-18T00:18:00', N'Received at destination hub'),
    (342, 59, 'Out for Delivery', N'Hyderabad', '2026-08-20T07:30:00', N'Out with delivery agent'),
    (343, 59, 'Delivered', N'Hyderabad', '2026-08-20T12:30:00', N'Delivered to recipient'),
    (344, 60, 'Booked', N'Chennai', '2026-08-21T10:30:00', N'Shipment booked'),
    (345, 60, 'Picked Up', N'Chennai', '2026-08-21T14:30:00', N'Collected by delivery partner'),
    (346, 60, 'In Transit', N'Chennai', '2026-08-21T18:54:00', N'Dispatched from origin'),
    (347, 60, 'Arrived at Hub', N'Delhi', '2026-08-22T05:54:00', N'Received at destination hub'),
    (348, 60, 'Out for Delivery', N'Delhi', '2026-08-22T12:30:00', N'Out with delivery agent'),
    (349, 60, 'Delivered', N'Delhi', '2026-08-22T15:30:00', N'Delivered to recipient'),
    (350, 61, 'Booked', N'Mumbai', '2026-08-23T09:10:00', N'Shipment booked'),
    (351, 61, 'Cancelled', N'Mumbai', '2026-08-23T10:10:00', N'Cancelled by customer'),
    (352, 62, 'Booked', N'Hyderabad', '2026-08-26T13:00:00', N'Shipment booked'),
    (353, 62, 'Picked Up', N'Hyderabad', '2026-08-26T14:00:00', N'Collected by delivery partner'),
    (354, 62, 'In Transit', N'Hyderabad', '2026-08-27T08:45:00', N'Dispatched from origin'),
    (355, 62, 'Arrived at Hub', N'Chennai', '2026-08-29T07:37:00', N'Received at destination hub'),
    (356, 62, 'Out for Delivery', N'Chennai', '2026-08-30T11:45:00', N'Out with delivery agent'),
    (357, 62, 'Delivered', N'Chennai', '2026-08-30T15:45:00', N'Delivered to recipient'),
    (358, 63, 'Booked', N'Delhi', '2026-09-04T16:10:00', N'Shipment booked'),
    (359, 63, 'Picked Up', N'Delhi', '2026-09-04T18:10:00', N'Collected by delivery partner'),
    (360, 63, 'In Transit', N'Delhi', '2026-09-04T21:14:00', N'Dispatched from origin'),
    (361, 63, 'Arrived at Hub', N'Kochi', '2026-09-05T04:54:00', N'Received at destination hub'),
    (362, 63, 'Out for Delivery', N'Kochi', '2026-09-05T09:30:00', N'Out with delivery agent'),
    (363, 63, 'Delivery Attempted', N'Kochi', '2026-09-05T12:30:00', N'Recipient unavailable'),
    (364, 63, 'Returned', N'Delhi', '2026-09-09T12:30:00', N'Returned to origin'),
    (365, 64, 'Booked', N'Bengaluru', '2026-09-05T16:45:00', N'Shipment booked'),
    (366, 64, 'Picked Up', N'Bengaluru', '2026-09-05T18:45:00', N'Collected by delivery partner'),
    (367, 64, 'In Transit', N'Bengaluru', '2026-09-06T16:39:00', N'Dispatched from origin'),
    (368, 64, 'Arrived at Hub', N'Kochi', '2026-09-08T23:24:00', N'Received at destination hub'),
    (369, 64, 'Out for Delivery', N'Kochi', '2026-09-10T08:15:00', N'Out with delivery agent'),
    (370, 64, 'Delivered', N'Kochi', '2026-09-10T12:15:00', N'Delivered to recipient'),
    (371, 65, 'Booked', N'Bengaluru', '2026-09-09T15:10:00', N'Shipment booked'),
    (372, 65, 'Picked Up', N'Bengaluru', '2026-09-09T16:10:00', N'Collected by delivery partner'),
    (373, 65, 'In Transit', N'Bengaluru', '2026-09-10T10:35:00', N'Dispatched from origin'),
    (374, 65, 'Arrived at Hub', N'Kolkata', '2026-09-12T08:37:00', N'Received at destination hub'),
    (375, 65, 'Out for Delivery', N'Kolkata', '2026-09-13T12:15:00', N'Out with delivery agent'),
    (376, 65, 'Delivery Attempted', N'Kolkata', '2026-09-13T17:15:00', N'Recipient unavailable'),
    (377, 65, 'Returned', N'Bengaluru', '2026-09-17T17:15:00', N'Returned to origin'),
    (378, 66, 'Booked', N'Chennai', '2026-09-20T09:15:00', N'Shipment booked'),
    (379, 66, 'Picked Up', N'Chennai', '2026-09-20T12:15:00', N'Collected by delivery partner'),
    (380, 66, 'In Transit', N'Chennai', '2026-09-20T17:48:00', N'Dispatched from origin'),
    (381, 66, 'Arrived at Hub', N'Kochi', '2026-09-21T07:40:00', N'Received at destination hub'),
    (382, 66, 'Out for Delivery', N'Kochi', '2026-09-21T16:00:00', N'Out with delivery agent'),
    (383, 66, 'Delivered', N'Kochi', '2026-09-21T19:00:00', N'Delivered to recipient'),
    (384, 67, 'Booked', N'Delhi', '2026-09-20T17:10:00', N'Shipment booked'),
    (385, 67, 'Picked Up', N'Delhi', '2026-09-20T18:10:00', N'Collected by delivery partner'),
    (386, 67, 'In Transit', N'Delhi', '2026-09-21T17:14:00', N'Dispatched from origin'),
    (387, 67, 'Arrived at Hub', N'Kolkata', '2026-09-24T02:54:00', N'Received at destination hub'),
    (388, 67, 'Out for Delivery', N'Kolkata', '2026-09-25T13:30:00', N'Out with delivery agent'),
    (389, 67, 'Delivered', N'Kolkata', '2026-09-25T17:30:00', N'Delivered to recipient'),
    (390, 68, 'Booked', N'Mumbai', '2026-10-01T08:45:00', N'Shipment booked'),
    (391, 68, 'Picked Up', N'Mumbai', '2026-10-01T09:45:00', N'Collected by delivery partner'),
    (392, 68, 'In Transit', N'Mumbai', '2026-10-02T00:54:00', N'Dispatched from origin'),
    (393, 68, 'Arrived at Hub', N'Ahmedabad', '2026-10-03T14:46:00', N'Received at destination hub'),
    (394, 68, 'Out for Delivery', N'Ahmedabad', '2026-10-04T13:30:00', N'Out with delivery agent'),
    (395, 68, 'Delivered', N'Ahmedabad', '2026-10-04T16:30:00', N'Delivered to recipient'),
    (396, 69, 'Booked', N'Bengaluru', '2026-10-03T10:10:00', N'Shipment booked'),
    (397, 69, 'Picked Up', N'Bengaluru', '2026-10-03T12:10:00', N'Collected by delivery partner'),
    (398, 69, 'In Transit', N'Bengaluru', '2026-10-04T16:20:00', N'Dispatched from origin'),
    (399, 69, 'Arrived at Hub', N'Chennai', '2026-10-07T14:45:00', N'Received at destination hub'),
    (400, 69, 'Out for Delivery', N'Chennai', '2026-10-09T09:00:00', N'Out with delivery agent');
INSERT INTO dbo.TrackingEvents (EventID, ShipmentID, EventStatus, EventLocation, EventTime, Remarks)
VALUES
    (401, 69, 'Delivered', N'Chennai', '2026-10-09T14:00:00', N'Delivered to recipient'),
    (402, 70, 'Booked', N'Chennai', '2026-10-06T11:45:00', N'Shipment booked'),
    (403, 70, 'Picked Up', N'Chennai', '2026-10-06T13:45:00', N'Collected by delivery partner'),
    (404, 70, 'In Transit', N'Chennai', '2026-10-07T18:42:00', N'Dispatched from origin'),
    (405, 70, 'Arrived at Hub', N'Hyderabad', '2026-10-10T19:04:00', N'Received at destination hub'),
    (406, 70, 'Out for Delivery', N'Hyderabad', '2026-10-12T14:30:00', N'Out with delivery agent'),
    (407, 70, 'Delivered', N'Hyderabad', '2026-10-12T17:30:00', N'Delivered to recipient'),
    (408, 71, 'Booked', N'Hyderabad', '2026-10-07T08:00:00', N'Shipment booked'),
    (409, 71, 'Picked Up', N'Hyderabad', '2026-10-07T12:00:00', N'Collected by delivery partner'),
    (410, 71, 'In Transit', N'Hyderabad', '2026-10-08T17:39:00', N'Dispatched from origin'),
    (411, 71, 'Arrived at Hub', N'Kochi', '2026-10-11T19:46:00', N'Received at destination hub'),
    (412, 71, 'Out for Delivery', N'Kochi', '2026-10-13T16:15:00', N'Out with delivery agent'),
    (413, 71, 'Delivery Attempted', N'Kochi', '2026-10-13T19:15:00', N'Recipient unavailable'),
    (414, 71, 'Returned', N'Hyderabad', '2026-10-17T19:15:00', N'Returned to origin'),
    (415, 72, 'Booked', N'Mumbai', '2026-10-07T16:00:00', N'Shipment booked'),
    (416, 72, 'Picked Up', N'Mumbai', '2026-10-07T20:00:00', N'Collected by delivery partner'),
    (417, 72, 'In Transit', N'Mumbai', '2026-10-07T23:03:00', N'Dispatched from origin'),
    (418, 72, 'Arrived at Hub', N'Kolkata', '2026-10-08T06:40:00', N'Received at destination hub'),
    (419, 72, 'Out for Delivery', N'Kolkata', '2026-10-08T11:15:00', N'Out with delivery agent'),
    (420, 72, 'Delivered', N'Kolkata', '2026-10-08T14:15:00', N'Delivered to recipient'),
    (421, 73, 'Booked', N'Bengaluru', '2026-10-08T08:15:00', N'Shipment booked'),
    (422, 73, 'Picked Up', N'Bengaluru', '2026-10-08T09:15:00', N'Collected by delivery partner'),
    (423, 73, 'In Transit', N'Bengaluru', '2026-10-08T14:18:00', N'Dispatched from origin'),
    (424, 74, 'Booked', N'Bengaluru', '2026-10-09T12:45:00', N'Shipment booked'),
    (425, 74, 'Picked Up', N'Bengaluru', '2026-10-09T15:45:00', N'Collected by delivery partner'),
    (426, 74, 'In Transit', N'Bengaluru', '2026-10-09T19:51:00', N'Dispatched from origin'),
    (427, 74, 'Arrived at Hub', N'Hyderabad', '2026-10-10T06:06:00', N'Received at destination hub'),
    (428, 74, 'Out for Delivery', N'Hyderabad', '2026-10-10T12:15:00', N'Out with delivery agent'),
    (429, 74, 'Delivered', N'Hyderabad', '2026-10-10T17:15:00', N'Delivered to recipient'),
    (430, 75, 'Booked', N'Bengaluru', '2026-10-12T09:00:00', N'Shipment booked'),
    (431, 75, 'Picked Up', N'Bengaluru', '2026-10-12T10:00:00', N'Collected by delivery partner'),
    (432, 75, 'In Transit', N'Bengaluru', '2026-10-13T10:18:00', N'Dispatched from origin'),
    (433, 75, 'Arrived at Hub', N'Lucknow', '2026-10-15T23:03:00', N'Received at destination hub'),
    (434, 75, 'Out for Delivery', N'Lucknow', '2026-10-17T11:30:00', N'Out with delivery agent'),
    (435, 75, 'Delivered', N'Lucknow', '2026-10-17T14:30:00', N'Delivered to recipient'),
    (436, 76, 'Booked', N'Mumbai', '2026-10-19T09:00:00', N'Shipment booked'),
    (437, 76, 'Picked Up', N'Mumbai', '2026-10-19T13:00:00', N'Collected by delivery partner'),
    (438, 76, 'In Transit', N'Mumbai', '2026-10-20T03:54:00', N'Dispatched from origin'),
    (439, 76, 'Arrived at Hub', N'Delhi', '2026-10-21T17:09:00', N'Received at destination hub'),
    (440, 76, 'Out for Delivery', N'Delhi', '2026-10-22T15:30:00', N'Out with delivery agent'),
    (441, 76, 'Delivered', N'Delhi', '2026-10-22T18:30:00', N'Delivered to recipient'),
    (442, 77, 'Booked', N'Bengaluru', '2026-10-20T16:15:00', N'Shipment booked'),
    (443, 77, 'Picked Up', N'Bengaluru', '2026-10-20T20:15:00', N'Collected by delivery partner'),
    (444, 77, 'In Transit', N'Bengaluru', '2026-10-21T23:51:00', N'Dispatched from origin'),
    (445, 77, 'Arrived at Hub', N'Ahmedabad', '2026-10-24T20:51:00', N'Received at destination hub'),
    (446, 77, 'Out for Delivery', N'Ahmedabad', '2026-10-26T14:15:00', N'Out with delivery agent'),
    (447, 77, 'Delivered', N'Ahmedabad', '2026-10-26T17:15:00', N'Delivered to recipient'),
    (448, 78, 'Booked', N'Chennai', '2026-10-23T17:30:00', N'Shipment booked'),
    (449, 78, 'Picked Up', N'Chennai', '2026-10-23T18:30:00', N'Collected by delivery partner'),
    (450, 78, 'In Transit', N'Chennai', '2026-10-24T22:21:00', N'Dispatched from origin'),
    (451, 78, 'Arrived at Hub', N'Mumbai', '2026-10-27T19:58:00', N'Received at destination hub'),
    (452, 78, 'Out for Delivery', N'Mumbai', '2026-10-29T13:45:00', N'Out with delivery agent'),
    (453, 78, 'Delivered', N'Mumbai', '2026-10-29T16:45:00', N'Delivered to recipient'),
    (454, 79, 'Booked', N'Kolkata', '2026-11-04T09:10:00', N'Shipment booked'),
    (455, 79, 'Picked Up', N'Kolkata', '2026-11-04T12:10:00', N'Collected by delivery partner'),
    (456, 79, 'In Transit', N'Kolkata', '2026-11-05T02:47:00', N'Dispatched from origin'),
    (457, 79, 'Arrived at Hub', N'Lucknow', '2026-11-06T15:19:00', N'Received at destination hub'),
    (458, 80, 'Booked', N'Bengaluru', '2026-11-06T13:30:00', N'Shipment booked'),
    (459, 80, 'Picked Up', N'Bengaluru', '2026-11-06T14:30:00', N'Collected by delivery partner'),
    (460, 80, 'In Transit', N'Bengaluru', '2026-11-07T13:27:00', N'Dispatched from origin'),
    (461, 80, 'Arrived at Hub', N'Kochi', '2026-11-09T22:49:00', N'Received at destination hub'),
    (462, 80, 'Out for Delivery', N'Kochi', '2026-11-11T09:15:00', N'Out with delivery agent'),
    (463, 80, 'Delivered', N'Kochi', '2026-11-11T13:15:00', N'Delivered to recipient'),
    (464, 81, 'Booked', N'Bengaluru', '2026-11-18T12:00:00', N'Shipment booked'),
    (465, 81, 'Picked Up', N'Bengaluru', '2026-11-18T14:00:00', N'Collected by delivery partner'),
    (466, 81, 'In Transit', N'Bengaluru', '2026-11-20T04:39:00', N'Dispatched from origin'),
    (467, 81, 'Arrived at Hub', N'Mumbai', '2026-11-24T05:16:00', N'Received at destination hub'),
    (468, 81, 'Out for Delivery', N'Mumbai', '2026-11-26T15:15:00', N'Out with delivery agent'),
    (469, 81, 'Delivered', N'Mumbai', '2026-11-26T19:15:00', N'Delivered to recipient'),
    (470, 82, 'Booked', N'Bengaluru', '2026-11-19T09:00:00', N'Shipment booked'),
    (471, 82, 'Picked Up', N'Bengaluru', '2026-11-19T13:00:00', N'Collected by delivery partner'),
    (472, 82, 'In Transit', N'Bengaluru', '2026-11-19T22:24:00', N'Dispatched from origin'),
    (473, 82, 'Arrived at Hub', N'Chennai', '2026-11-20T21:54:00', N'Received at destination hub'),
    (474, 82, 'Out for Delivery', N'Chennai', '2026-11-21T12:00:00', N'Out with delivery agent'),
    (475, 82, 'Delivered', N'Chennai', '2026-11-21T16:00:00', N'Delivered to recipient'),
    (476, 83, 'Booked', N'Mumbai', '2026-11-23T08:00:00', N'Shipment booked'),
    (477, 83, 'Picked Up', N'Mumbai', '2026-11-23T09:00:00', N'Collected by delivery partner'),
    (478, 83, 'In Transit', N'Mumbai', '2026-11-23T23:27:00', N'Dispatched from origin'),
    (479, 83, 'Arrived at Hub', N'Hyderabad', '2026-11-25T11:34:00', N'Received at destination hub'),
    (480, 83, 'Out for Delivery', N'Hyderabad', '2026-11-26T09:15:00', N'Out with delivery agent'),
    (481, 83, 'Delivered', N'Hyderabad', '2026-11-26T13:15:00', N'Delivered to recipient'),
    (482, 84, 'Booked', N'Bengaluru', '2026-11-23T17:00:00', N'Shipment booked'),
    (483, 84, 'Cancelled', N'Bengaluru', '2026-11-23T18:00:00', N'Cancelled by customer'),
    (484, 85, 'Booked', N'Mumbai', '2026-11-24T10:00:00', N'Shipment booked'),
    (485, 85, 'Picked Up', N'Mumbai', '2026-11-24T13:00:00', N'Collected by delivery partner'),
    (486, 85, 'In Transit', N'Mumbai', '2026-11-24T17:45:00', N'Dispatched from origin'),
    (487, 85, 'Arrived at Hub', N'Delhi', '2026-11-25T05:37:00', N'Received at destination hub'),
    (488, 85, 'Out for Delivery', N'Delhi', '2026-11-25T12:45:00', N'Out with delivery agent'),
    (489, 85, 'Delivered', N'Delhi', '2026-11-25T17:45:00', N'Delivered to recipient'),
    (490, 86, 'Booked', N'Bengaluru', '2026-11-26T08:00:00', N'Shipment booked'),
    (491, 86, 'Picked Up', N'Bengaluru', '2026-11-26T11:00:00', N'Collected by delivery partner'),
    (492, 86, 'In Transit', N'Bengaluru', '2026-11-26T16:06:00', N'Dispatched from origin'),
    (493, 86, 'Arrived at Hub', N'Kochi', '2026-11-27T04:51:00', N'Received at destination hub'),
    (494, 86, 'Out for Delivery', N'Kochi', '2026-11-27T12:30:00', N'Out with delivery agent'),
    (495, 86, 'Delivered', N'Kochi', '2026-11-27T15:30:00', N'Delivered to recipient'),
    (496, 87, 'Booked', N'Mumbai', '2026-11-26T08:00:00', N'Shipment booked'),
    (497, 87, 'Picked Up', N'Mumbai', '2026-11-26T12:00:00', N'Collected by delivery partner'),
    (498, 87, 'In Transit', N'Mumbai', '2026-11-27T21:57:00', N'Dispatched from origin'),
    (499, 88, 'Booked', N'Bengaluru', '2026-11-26T10:00:00', N'Shipment booked'),
    (500, 88, 'Picked Up', N'Bengaluru', '2026-11-26T12:00:00', N'Collected by delivery partner');
INSERT INTO dbo.TrackingEvents (EventID, ShipmentID, EventStatus, EventLocation, EventTime, Remarks)
VALUES
    (501, 88, 'In Transit', N'Bengaluru', '2026-11-27T02:45:00', N'Dispatched from origin'),
    (502, 88, 'Arrived at Hub', N'Mumbai', '2026-11-28T15:37:00', N'Received at destination hub'),
    (503, 88, 'Out for Delivery', N'Mumbai', '2026-11-29T13:45:00', N'Out with delivery agent'),
    (504, 88, 'Delivered', N'Mumbai', '2026-11-29T18:45:00', N'Delivered to recipient'),
    (505, 89, 'Booked', N'Chennai', '2026-11-26T14:00:00', N'Shipment booked'),
    (506, 89, 'Picked Up', N'Chennai', '2026-11-26T17:00:00', N'Collected by delivery partner'),
    (507, 89, 'In Transit', N'Chennai', '2026-11-27T01:09:00', N'Dispatched from origin'),
    (508, 89, 'Arrived at Hub', N'Kochi', '2026-11-27T21:31:00', N'Received at destination hub'),
    (509, 89, 'Out for Delivery', N'Kochi', '2026-11-28T09:45:00', N'Out with delivery agent'),
    (510, 90, 'Booked', N'Bengaluru', '2026-11-29T10:00:00', N'Shipment booked');
SET IDENTITY_INSERT dbo.TrackingEvents OFF;
GO

GO

-- ===== database/04_create_indexes.sql =====
/* ShipSmart-SQL | 04 - Nonclustered indexes
   Primary keys and UNIQUE constraints already create indexes. SQL Server does NOT
   automatically index foreign keys, so the common join and filter columns are indexed here. */
USE ShipSmartDB;
GO

-- Customer history lookups, newest first
CREATE INDEX IX_Shipments_Customer_Booking
    ON dbo.Shipments (CustomerID, BookingDate) INCLUDE (ShipmentStatus, ShippingCharge);

-- Partner performance reports
CREATE INDEX IX_Shipments_Partner_Status
    ON dbo.Shipments (PartnerID, ShipmentStatus) INCLUDE (BookingDate, PromisedDeliveryDate, DeliveredDate);

CREATE INDEX IX_Shipments_Warehouse   ON dbo.Shipments (WarehouseID);
CREATE INDEX IX_Shipments_ServiceType ON dbo.Shipments (ServiceTypeID);

-- Date-range reports such as the monthly trend
CREATE INDEX IX_Shipments_BookingDate
    ON dbo.Shipments (BookingDate) INCLUDE (ShipmentStatus, ShippingCharge);

-- Latest tracking event per shipment
CREATE INDEX IX_TrackingEvents_Shipment_Time
    ON dbo.TrackingEvents (ShipmentID, EventTime DESC) INCLUDE (EventStatus, EventLocation);
-- ShipmentItems.ShipmentID is already covered by UQ_Items_Shipment_Name.
GO

GO

-- ===== database/05_create_views.sql =====
/* ShipSmart-SQL | 05 - Views */
USE ShipSmartDB;
GO

-- Fixed "as of" date so that delay results are reproducible with the sample data.
-- For live data, replace the literal with CAST(GETDATE() AS DATE).
CREATE OR ALTER VIEW dbo.vw_ReportingDate
AS
SELECT CAST('2026-12-01' AS DATE) AS AsOfDate;
GO

-- One readable row per shipment with all lookup names resolved
CREATE OR ALTER VIEW dbo.vw_ShipmentDetails
AS
SELECT s.ShipmentID, s.TrackingNumber, c.CustomerName, w.WarehouseName,
       p.PartnerName, st.ServiceName, s.DestinationCity, s.BookingDate,
       s.PromisedDeliveryDate, s.DeliveredDate, s.ShipmentStatus, s.ShippingCharge
FROM dbo.Shipments AS s
INNER JOIN dbo.Customers    AS c  ON c.CustomerID     = s.CustomerID
INNER JOIN dbo.Warehouses   AS w  ON w.WarehouseID    = s.WarehouseID
INNER JOIN dbo.ServiceTypes AS st ON st.ServiceTypeID = s.ServiceTypeID
LEFT JOIN dbo.DeliveryPartners AS p ON p.PartnerID    = s.PartnerID;  -- may be unassigned
GO

-- Delayed = delivered after the promised date, or still open after the promised date.
-- Returned and cancelled shipments are excluded.
CREATE OR ALTER VIEW dbo.vw_DelayedShipments
AS
SELECT s.ShipmentID, s.TrackingNumber, s.PartnerID, s.ShipmentStatus,
       s.PromisedDeliveryDate, s.DeliveredDate,
       DATEDIFF(DAY, s.PromisedDeliveryDate,
                COALESCE(CAST(s.DeliveredDate AS DATE), r.AsOfDate)) AS DaysLate
FROM dbo.Shipments AS s
CROSS JOIN dbo.vw_ReportingDate AS r
WHERE s.ShipmentStatus NOT IN ('Returned', 'Cancelled')
  AND COALESCE(CAST(s.DeliveredDate AS DATE), r.AsOfDate) > s.PromisedDeliveryDate;
GO

-- Success rate = Delivered / (Delivered + Returned). Open and cancelled shipments are ignored.
CREATE OR ALTER VIEW dbo.vw_PartnerPerformance
AS
SELECT p.PartnerID, p.PartnerName,
       COUNT(s.ShipmentID) AS AssignedShipments,
       SUM(CASE WHEN s.ShipmentStatus = 'Delivered' THEN 1 ELSE 0 END) AS DeliveredCount,
       SUM(CASE WHEN s.ShipmentStatus = 'Returned'  THEN 1 ELSE 0 END) AS ReturnedCount,
       CAST(100.0 * SUM(CASE WHEN s.ShipmentStatus = 'Delivered' THEN 1 ELSE 0 END)
            / NULLIF(SUM(CASE WHEN s.ShipmentStatus IN ('Delivered', 'Returned') THEN 1 ELSE 0 END), 0)
            AS DECIMAL(5,2)) AS SuccessRatePct,
       CAST(100.0 * SUM(CASE WHEN s.ShipmentStatus = 'Delivered'
                              AND CAST(s.DeliveredDate AS DATE) <= s.PromisedDeliveryDate THEN 1 ELSE 0 END)
            / NULLIF(SUM(CASE WHEN s.ShipmentStatus = 'Delivered' THEN 1 ELSE 0 END), 0)
            AS DECIMAL(5,2)) AS OnTimeRatePct
FROM dbo.DeliveryPartners AS p
LEFT JOIN dbo.Shipments AS s ON s.PartnerID = p.PartnerID
GROUP BY p.PartnerID, p.PartnerName;
GO

GO

-- ===== queries/06_basic_queries.sql =====
/* ShipSmart-SQL | 06 - Basic queries */
USE ShipSmartDB;
GO

-- [B01] SELECT, WHERE, ORDER BY: business customers, oldest registration first
SELECT CustomerID, CustomerName, City, RegistrationDate
FROM dbo.Customers
WHERE CustomerType = 'Business'
ORDER BY RegistrationDate, CustomerID;

-- [B02] DISTINCT: destination cities served
SELECT DISTINCT DestinationCity
FROM dbo.Shipments
ORDER BY DestinationCity;

-- [B03] TOP: five highest shipping charges
SELECT TOP (5) TrackingNumber, TotalWeightKg, ShippingCharge
FROM dbo.Shipments
ORDER BY ShippingCharge DESC, TrackingNumber;

-- [B04] Multiple conditions: COD shipments that are still open
SELECT TrackingNumber, ShipmentStatus, BookingDate, ShippingCharge
FROM dbo.Shipments
WHERE PaymentMode = 'COD'
  AND ShipmentStatus NOT IN ('Delivered', 'Returned', 'Cancelled')
ORDER BY BookingDate;

-- [B05] Date functions: shipments booked in Q3 2026
-- A half-open range includes all times on 30 September and can use an index.
SELECT TrackingNumber, BookingDate,
       DATENAME(MONTH, BookingDate) AS BookingMonth,
       DATEADD(DAY, 7, CAST(BookingDate AS DATE)) AS FollowUpDate
FROM dbo.Shipments
WHERE BookingDate >= '2026-07-01' AND BookingDate < '2026-10-01'
ORDER BY BookingDate;

-- [B06] CASE: classify shipments by weight
SELECT TrackingNumber, TotalWeightKg,
       CASE WHEN TotalWeightKg < 2  THEN 'Light'
            WHEN TotalWeightKg < 10 THEN 'Medium'
            ELSE 'Heavy'
       END AS WeightClass
FROM dbo.Shipments
ORDER BY ShipmentID;

GO

-- ===== queries/07_aggregate_queries.sql =====
/* ShipSmart-SQL | 07 - Aggregate queries */
USE ShipSmartDB;
GO

-- [A01] Overall figures
SELECT COUNT(*) AS TotalShipments,
       SUM(ShippingCharge) AS TotalCharges,
       CAST(AVG(ShippingCharge) AS DECIMAL(10,2)) AS AvgCharge,
       MIN(TotalWeightKg) AS MinWeightKg,
       MAX(TotalWeightKg) AS MaxWeightKg
FROM dbo.Shipments;

-- [A02] GROUP BY: shipments by current status
SELECT ShipmentStatus, COUNT(*) AS ShipmentCount
FROM dbo.Shipments
GROUP BY ShipmentStatus
ORDER BY ShipmentCount DESC, ShipmentStatus;

-- [A03] HAVING: customers with four or more shipments
-- WHERE filters rows before grouping; HAVING filters the groups.
SELECT CustomerID, COUNT(*) AS ShipmentCount, SUM(ShippingCharge) AS TotalCharges
FROM dbo.Shipments
GROUP BY CustomerID
HAVING COUNT(*) >= 4
ORDER BY ShipmentCount DESC, CustomerID;

-- [A04] Quantity, weight and declared value by item category
SELECT Category,
       SUM(Quantity) AS Units,
       SUM(Quantity * UnitWeightKg) AS TotalWeightKg,
       SUM(Quantity * DeclaredValue) AS TotalDeclaredValue
FROM dbo.ShipmentItems
GROUP BY Category
ORDER BY TotalDeclaredValue DESC, Category;

GO

-- ===== queries/08_joins.sql =====
/* ShipSmart-SQL | 08 - Joins */
USE ShipSmartDB;
GO

-- [J01] INNER JOIN: shipments with customer names
SELECT TOP (10) s.TrackingNumber, c.CustomerName, s.ShipmentStatus
FROM dbo.Shipments AS s
INNER JOIN dbo.Customers AS c ON c.CustomerID = s.CustomerID
ORDER BY s.ShipmentID;

-- [J02] LEFT JOIN: every delivery partner, including those with no shipments
SELECT p.PartnerName, COUNT(s.ShipmentID) AS ShipmentCount  -- COUNT(column) ignores NULLs
FROM dbo.DeliveryPartners AS p
LEFT JOIN dbo.Shipments AS s ON s.PartnerID = p.PartnerID
GROUP BY p.PartnerID, p.PartnerName
ORDER BY ShipmentCount DESC, p.PartnerName;

-- [J03] RIGHT JOIN: keeps every customer (the table on the right)
SELECT c.CustomerName, COUNT(s.ShipmentID) AS ShipmentCount
FROM dbo.Shipments AS s
RIGHT JOIN dbo.Customers AS c ON c.CustomerID = s.CustomerID
GROUP BY c.CustomerID, c.CustomerName
ORDER BY ShipmentCount, c.CustomerName;

-- [J04] Multiple tables: full manifest of one shipment
SELECT s.TrackingNumber, c.CustomerName, w.WarehouseName, st.ServiceName,
       i.ItemName, i.Quantity, i.UnitWeightKg
FROM dbo.Shipments AS s
INNER JOIN dbo.Customers     AS c  ON c.CustomerID     = s.CustomerID
INNER JOIN dbo.Warehouses    AS w  ON w.WarehouseID    = s.WarehouseID
INNER JOIN dbo.ServiceTypes  AS st ON st.ServiceTypeID = s.ServiceTypeID
INNER JOIN dbo.ShipmentItems AS i  ON i.ShipmentID     = s.ShipmentID
WHERE s.TrackingNumber = 'SS202600010'
ORDER BY i.ItemName;

-- [J05] Tracking history of one shipment
SELECT s.TrackingNumber, e.EventTime, e.EventStatus, e.EventLocation, e.Remarks
FROM dbo.Shipments AS s
INNER JOIN dbo.TrackingEvents AS e ON e.ShipmentID = s.ShipmentID
WHERE s.TrackingNumber = 'SS202600010'
ORDER BY e.EventTime;

GO

-- ===== queries/09_subqueries_ctes.sql =====
/* ShipSmart-SQL | 09 - Subqueries and CTEs */
USE ShipSmartDB;
GO

-- [S01] Scalar subquery: shipments charged above the overall average
SELECT TrackingNumber, ShippingCharge
FROM dbo.Shipments
WHERE ShippingCharge > (SELECT AVG(ShippingCharge) FROM dbo.Shipments)
ORDER BY ShippingCharge DESC, TrackingNumber;

-- [S02] IN subquery: customers who have used Priority Overnight
SELECT CustomerID, CustomerName
FROM dbo.Customers
WHERE CustomerID IN (
    SELECT s.CustomerID
    FROM dbo.Shipments AS s
    INNER JOIN dbo.ServiceTypes AS st ON st.ServiceTypeID = s.ServiceTypeID
    WHERE st.ServiceName = 'Priority Overnight')
ORDER BY CustomerID;

-- [S03] Correlated subquery: each customer's most recent shipment
-- The inner query refers to the current row of the outer query.
SELECT s.CustomerID, s.TrackingNumber, s.BookingDate
FROM dbo.Shipments AS s
WHERE s.BookingDate = (SELECT MAX(x.BookingDate)
                       FROM dbo.Shipments AS x
                       WHERE x.CustomerID = s.CustomerID)
ORDER BY s.CustomerID;

-- [S04] Correlated subquery: heavier than the average for the same service type
SELECT s.TrackingNumber, s.ServiceTypeID, s.TotalWeightKg
FROM dbo.Shipments AS s
WHERE s.TotalWeightKg > (SELECT AVG(x.TotalWeightKg)
                         FROM dbo.Shipments AS x
                         WHERE x.ServiceTypeID = s.ServiceTypeID)
ORDER BY s.ServiceTypeID, s.TotalWeightKg DESC, s.TrackingNumber;

-- [S05] CTE: warehouses handling more than the average number of shipments
WITH WarehouseLoad AS (
    SELECT WarehouseID, COUNT(*) AS ShipmentCount
    FROM dbo.Shipments
    GROUP BY WarehouseID
)
SELECT w.WarehouseName, l.ShipmentCount
FROM WarehouseLoad AS l
INNER JOIN dbo.Warehouses AS w ON w.WarehouseID = l.WarehouseID
WHERE l.ShipmentCount > (SELECT AVG(1.0 * ShipmentCount) FROM WarehouseLoad)
ORDER BY l.ShipmentCount DESC, w.WarehouseName;

GO

-- ===== queries/10_window_functions.sql =====
/* ShipSmart-SQL | 10 - Window functions */
USE ShipSmartDB;
GO

-- [W01] ROW_NUMBER with PARTITION BY: latest tracking event per shipment
WITH Ordered AS (
    SELECT ShipmentID, EventStatus, EventLocation, EventTime,
           ROW_NUMBER() OVER (PARTITION BY ShipmentID ORDER BY EventTime DESC, EventID DESC) AS rn
    FROM dbo.TrackingEvents
)
SELECT ShipmentID, EventStatus, EventLocation, EventTime
FROM Ordered
WHERE rn = 1
ORDER BY ShipmentID;

-- [W02] RANK and DENSE_RANK: after a tie, RANK skips numbers and DENSE_RANK does not
SELECT CustomerID, COUNT(*) AS ShipmentCount,
       RANK()       OVER (ORDER BY COUNT(*) DESC) AS RankNo,
       DENSE_RANK() OVER (ORDER BY COUNT(*) DESC) AS DenseRankNo
FROM dbo.Shipments
GROUP BY CustomerID
ORDER BY RankNo, CustomerID;

-- [W03] Top two shipments by charge within each warehouse
WITH Ranked AS (
    SELECT WarehouseID, TrackingNumber, ShippingCharge,
           ROW_NUMBER() OVER (PARTITION BY WarehouseID
                              ORDER BY ShippingCharge DESC, TrackingNumber) AS PositionNo
    FROM dbo.Shipments
)
SELECT WarehouseID, PositionNo, TrackingNumber, ShippingCharge
FROM Ranked
WHERE PositionNo <= 2
ORDER BY WarehouseID, PositionNo;

-- [W04] Running total of delivered revenue by delivery month
WITH Monthly AS (
    SELECT DATEFROMPARTS(YEAR(DeliveredDate), MONTH(DeliveredDate), 1) AS MonthStart,
           SUM(ShippingCharge) AS Revenue
    FROM dbo.Shipments
    WHERE ShipmentStatus = 'Delivered'
    GROUP BY DATEFROMPARTS(YEAR(DeliveredDate), MONTH(DeliveredDate), 1)
)
SELECT MonthStart, Revenue,
       SUM(Revenue) OVER (ORDER BY MonthStart
                          ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS RunningRevenue
FROM Monthly
ORDER BY MonthStart;

GO

-- ===== queries/11_business_analysis.sql =====
/* ShipSmart-SQL | 11 - Business analysis */
USE ShipSmartDB;
GO

-- [BQ01] Which customers create the most shipments?
-- Logic: count bookings per customer; WITH TIES is avoided so that exactly five rows return.
SELECT TOP (5) c.CustomerName, c.CustomerType, COUNT(*) AS ShipmentCount,
       SUM(s.ShippingCharge) AS BookedValue
FROM dbo.Customers AS c
INNER JOIN dbo.Shipments AS s ON s.CustomerID = c.CustomerID
GROUP BY c.CustomerID, c.CustomerName, c.CustomerType
ORDER BY ShipmentCount DESC, BookedValue DESC, c.CustomerName;

-- [BQ02] Which delivery partners have the highest delivery success rate?
-- Logic: only completed outcomes (Delivered or Returned) count. Sample size is shown.
SELECT PartnerName, DeliveredCount, ReturnedCount, SuccessRatePct
FROM dbo.vw_PartnerPerformance
WHERE SuccessRatePct IS NOT NULL
ORDER BY SuccessRatePct DESC, DeliveredCount DESC, PartnerName;

-- [BQ03] Which warehouses handle the most shipments?
-- Logic: LEFT JOIN keeps warehouses with no shipments; share is a percentage of all shipments.
SELECT w.WarehouseName, COUNT(s.ShipmentID) AS ShipmentCount,
       CAST(100.0 * COUNT(s.ShipmentID) / SUM(COUNT(s.ShipmentID)) OVER () AS DECIMAL(5,2)) AS SharePct
FROM dbo.Warehouses AS w
LEFT JOIN dbo.Shipments AS s ON s.WarehouseID = w.WarehouseID
GROUP BY w.WarehouseID, w.WarehouseName
ORDER BY ShipmentCount DESC, w.WarehouseName;

-- [BQ04] What is the average delivery time?
-- Logic: hours from booking to delivery, converted to days, for delivered shipments only.
SELECT st.ServiceName, st.PromisedDays, COUNT(*) AS DeliveredCount,
       CAST(AVG(DATEDIFF(HOUR, s.BookingDate, s.DeliveredDate) / 24.0) AS DECIMAL(5,2)) AS AvgDeliveryDays
FROM dbo.Shipments AS s
INNER JOIN dbo.ServiceTypes AS st ON st.ServiceTypeID = s.ServiceTypeID
WHERE s.ShipmentStatus = 'Delivered'
GROUP BY st.ServiceName, st.PromisedDays
ORDER BY AvgDeliveryDays, st.ServiceName;

-- [BQ04b] Overall average delivery time
SELECT CAST(AVG(DATEDIFF(HOUR, BookingDate, DeliveredDate) / 24.0) AS DECIMAL(5,2)) AS AvgDeliveryDays
FROM dbo.Shipments
WHERE ShipmentStatus = 'Delivered';

-- [BQ05] Which shipments are delayed?
-- Logic: see vw_DelayedShipments (late deliveries plus overdue open shipments).
SELECT TrackingNumber, ShipmentStatus, PromisedDeliveryDate, DeliveredDate, DaysLate
FROM dbo.vw_DelayedShipments
ORDER BY DaysLate DESC, TrackingNumber;

-- [BQ06] What is the monthly shipment trend?
-- Logic: group by booking month; LAG compares each month with the previous one.
WITH Monthly AS (
    SELECT DATEFROMPARTS(YEAR(BookingDate), MONTH(BookingDate), 1) AS MonthStart,
           COUNT(*) AS ShipmentCount
    FROM dbo.Shipments
    GROUP BY DATEFROMPARTS(YEAR(BookingDate), MONTH(BookingDate), 1)
)
SELECT MonthStart, ShipmentCount,
       ShipmentCount - LAG(ShipmentCount) OVER (ORDER BY MonthStart) AS ChangeFromPrevious
FROM Monthly
ORDER BY MonthStart;

-- [BQ07] Which service type is most popular?
-- Logic: popularity = number of bookings; booked value is shown for comparison.
SELECT st.ServiceName, COUNT(s.ShipmentID) AS ShipmentCount,
       SUM(s.ShippingCharge) AS BookedValue
FROM dbo.ServiceTypes AS st
LEFT JOIN dbo.Shipments AS s ON s.ServiceTypeID = st.ServiceTypeID
GROUP BY st.ServiceTypeID, st.ServiceName
ORDER BY ShipmentCount DESC, st.ServiceName;

-- [BQ08] Which customers have never placed a shipment?
-- Logic: NOT EXISTS is safe with NULLs, unlike NOT IN.
SELECT c.CustomerID, c.CustomerName, c.City, c.RegistrationDate
FROM dbo.Customers AS c
WHERE NOT EXISTS (SELECT 1 FROM dbo.Shipments AS s WHERE s.CustomerID = c.CustomerID)
ORDER BY c.CustomerID;

-- [BQ09] Which delivery partner performs best?
-- Logic: score = 50% success rate + 50% on-time rate, for partners with at least
-- five completed shipments. The weights are a business assumption.
SELECT TOP (3) PartnerName, DeliveredCount + ReturnedCount AS CompletedShipments,
       SuccessRatePct, OnTimeRatePct,
       CAST(0.5 * SuccessRatePct + 0.5 * OnTimeRatePct AS DECIMAL(5,2)) AS PerformanceScore
FROM dbo.vw_PartnerPerformance
WHERE DeliveredCount + ReturnedCount >= 5
ORDER BY PerformanceScore DESC, CompletedShipments DESC, PartnerName;

-- [BQ10] What is the total shipping revenue?
-- Logic: revenue is recognised only on delivery. Open value is not yet earned;
-- returned and cancelled charges are shown separately.
SELECT SUM(CASE WHEN ShipmentStatus = 'Delivered' THEN ShippingCharge ELSE 0 END) AS RecognisedRevenue,
       SUM(CASE WHEN ShipmentStatus NOT IN ('Delivered', 'Returned', 'Cancelled')
                THEN ShippingCharge ELSE 0 END) AS OpenValue,
       SUM(CASE WHEN ShipmentStatus IN ('Returned', 'Cancelled')
                THEN ShippingCharge ELSE 0 END) AS ReturnedOrCancelledValue,
       SUM(ShippingCharge) AS TotalBookedValue
FROM dbo.Shipments;

GO

-- ===== queries/12_validation_queries.sql =====
/* ShipSmart-SQL | 12 - Validation queries
   Every row should show PASS. */
USE ShipSmartDB;
GO

-- [V00] Row counts
SELECT 'Customers' AS TableName, COUNT(*) AS TotalRows FROM dbo.Customers
UNION ALL SELECT 'Warehouses', COUNT(*) FROM dbo.Warehouses
UNION ALL SELECT 'DeliveryPartners', COUNT(*) FROM dbo.DeliveryPartners
UNION ALL SELECT 'ServiceTypes', COUNT(*) FROM dbo.ServiceTypes
UNION ALL SELECT 'Shipments', COUNT(*) FROM dbo.Shipments
UNION ALL SELECT 'ShipmentItems', COUNT(*) FROM dbo.ShipmentItems
UNION ALL SELECT 'TrackingEvents', COUNT(*) FROM dbo.TrackingEvents;

-- [V99] Data quality checks
WITH Checks AS (
    SELECT 'V01' AS CheckID, 'At least 30 customers' AS CheckName, (
    SELECT CASE WHEN COUNT(*) >= 30 THEN 0 ELSE 1 END FROM dbo.Customers) AS Failures UNION ALL
    SELECT 'V02' AS CheckID, 'At least 5 warehouses' AS CheckName, (
    SELECT CASE WHEN COUNT(*) >= 5 THEN 0 ELSE 1 END FROM dbo.Warehouses) AS Failures UNION ALL
    SELECT 'V03' AS CheckID, 'At least 10 delivery partners' AS CheckName, (
    SELECT CASE WHEN COUNT(*) >= 10 THEN 0 ELSE 1 END FROM dbo.DeliveryPartners) AS Failures UNION ALL
    SELECT 'V04' AS CheckID, 'Exactly 5 service types' AS CheckName, (
    SELECT CASE WHEN COUNT(*) = 5 THEN 0 ELSE 1 END FROM dbo.ServiceTypes) AS Failures UNION ALL
    SELECT 'V05' AS CheckID, 'At least 50 shipments' AS CheckName, (
    SELECT CASE WHEN COUNT(*) >= 50 THEN 0 ELSE 1 END FROM dbo.Shipments) AS Failures UNION ALL
    SELECT 'V06' AS CheckID, 'At least 100 shipment items' AS CheckName, (
    SELECT CASE WHEN COUNT(*) >= 100 THEN 0 ELSE 1 END FROM dbo.ShipmentItems) AS Failures UNION ALL
    SELECT 'V07' AS CheckID, 'At least 200 tracking events' AS CheckName, (
    SELECT CASE WHEN COUNT(*) >= 200 THEN 0 ELSE 1 END FROM dbo.TrackingEvents) AS Failures UNION ALL
    SELECT 'V08' AS CheckID, 'Every shipment has items' AS CheckName, (
    SELECT COUNT(*) FROM dbo.Shipments AS s
    WHERE NOT EXISTS (SELECT 1 FROM dbo.ShipmentItems AS i WHERE i.ShipmentID = s.ShipmentID)) AS Failures UNION ALL
    SELECT 'V09' AS CheckID, 'Shipment weight equals sum of item weights' AS CheckName, (
    SELECT COUNT(*) FROM dbo.Shipments AS s
    WHERE s.TotalWeightKg <> (SELECT SUM(i.Quantity * i.UnitWeightKg) FROM dbo.ShipmentItems AS i
                              WHERE i.ShipmentID = s.ShipmentID)) AS Failures UNION ALL
    SELECT 'V10' AS CheckID, 'Charge equals base charge plus weight times rate' AS CheckName, (
    SELECT COUNT(*) FROM dbo.Shipments AS s
    INNER JOIN dbo.ServiceTypes AS st ON st.ServiceTypeID = s.ServiceTypeID
    WHERE ABS(s.ShippingCharge - (st.BaseCharge + st.RatePerKg * s.TotalWeightKg)) > 0.01) AS Failures UNION ALL
    SELECT 'V11' AS CheckID, 'Latest tracking event matches shipment status' AS CheckName, (
    SELECT COUNT(*) FROM dbo.Shipments AS s
    INNER JOIN (SELECT ShipmentID, EventStatus,
                       ROW_NUMBER() OVER (PARTITION BY ShipmentID ORDER BY EventTime DESC, EventID DESC) AS rn
                FROM dbo.TrackingEvents) AS e ON e.ShipmentID = s.ShipmentID AND e.rn = 1
    WHERE s.ShipmentStatus <> CASE e.EventStatus WHEN 'Arrived at Hub' THEN 'In Transit'
                                   WHEN 'Delivery Attempted' THEN 'Out for Delivery'
                                   ELSE e.EventStatus END) AS Failures UNION ALL
    SELECT 'V12' AS CheckID, 'First event is Booked at the booking time' AS CheckName, (
    SELECT COUNT(*) FROM dbo.Shipments AS s
    WHERE NOT EXISTS (SELECT 1 FROM dbo.TrackingEvents AS e
                      WHERE e.ShipmentID = s.ShipmentID AND e.EventStatus = 'Booked'
                        AND e.EventTime = s.BookingDate)
       OR EXISTS (SELECT 1 FROM dbo.TrackingEvents AS e
                  WHERE e.ShipmentID = s.ShipmentID AND e.EventTime < s.BookingDate)) AS Failures UNION ALL
    SELECT 'V13' AS CheckID, 'Delivered date matches the Delivered event' AS CheckName, (
    SELECT COUNT(*) FROM dbo.Shipments AS s
    WHERE s.ShipmentStatus = 'Delivered'
      AND NOT EXISTS (SELECT 1 FROM dbo.TrackingEvents AS e
                      WHERE e.ShipmentID = s.ShipmentID AND e.EventStatus = 'Delivered'
                        AND e.EventTime = s.DeliveredDate)) AS Failures UNION ALL
    SELECT 'V14' AS CheckID, 'Shipments past booking have a partner (except cancelled)' AS CheckName, (
    SELECT COUNT(*) FROM dbo.Shipments
    WHERE PartnerID IS NULL AND ShipmentStatus NOT IN ('Booked', 'Cancelled')) AS Failures UNION ALL
    SELECT 'V15' AS CheckID, 'No orphan shipment items or events' AS CheckName, (
    SELECT (SELECT COUNT(*) FROM dbo.ShipmentItems AS i
            LEFT JOIN dbo.Shipments AS s ON s.ShipmentID = i.ShipmentID WHERE s.ShipmentID IS NULL)
         + (SELECT COUNT(*) FROM dbo.TrackingEvents AS e
            LEFT JOIN dbo.Shipments AS s ON s.ShipmentID = e.ShipmentID WHERE s.ShipmentID IS NULL)) AS Failures
)
SELECT CheckID, CheckName, Failures,
       CASE WHEN Failures = 0 THEN 'PASS' ELSE 'FAIL' END AS Result
FROM Checks
ORDER BY CheckID;

GO
