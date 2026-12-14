# ShipSmart-SQL: Logistics and Shipment Management System

A Microsoft SQL Server (T-SQL) project that models how a courier company books, moves, tracks and analyses shipments.

> **All sample data is synthetic.** Every person, company, email, phone number and transaction is fictitious.

## Project overview

ShipSmart-SQL is a relational database with 7 tables, constraints that protect data quality, 3 reporting views plus 1 reporting-date view, indexes, and query sets ranging from basic filtering to window functions.

| Data | Rows |
|---|---|
| Customers | 36 |
| Warehouses | 6 |
| Delivery partners | 12 |
| Service types | 5 |
| Shipments | 90 |
| Shipment items | 200 |
| Tracking events | 510 |

## Problem statement

A logistics company needs one reliable place to record shipments and their movement. Without it, staff cannot easily tell which shipments are late, which partners perform well, where the workload sits, or how much revenue has been earned.

## Objectives

- Design a normalised schema with referential integrity
- Enforce business rules in the database using constraints
- Answer operational and business questions with SQL
- Provide reusable views, supporting indexes and validation checks

## Technologies used

- Microsoft SQL Server 2017 or later (T-SQL)
- Visual Studio Code with the **SQL Server (mssql)** extension
- Git and GitHub

## Project structure

```text
ShipSmart-SQL/
├── README.md
├── ShipSmart_Full_Script.sql      # scripts 01-12 in one file
├── database/                      # 01 database, 02 tables, 03 data, 04 indexes, 05 views
├── queries/                       # 06 basic ... 11 business, 12 validation
├── tests/constraint_tests.sql     # proves constraints reject bad data
├── outputs/expected_outputs.md    # reference results
├── docs/                          # data dictionary, business questions, checklist, guides
└── .vscode/extensions.json
```

## Database schema

`Shipments` is the central table. Each shipment belongs to one customer, warehouse and service type, has at most one delivery partner, and has many items and tracking events. See the [data dictionary](docs/data_dictionary.md).

## ER diagram

```mermaid
erDiagram
    Customers ||--o{ Shipments : places
    Warehouses ||--o{ Shipments : dispatches
    DeliveryPartners |o--o{ Shipments : delivers
    ServiceTypes ||--o{ Shipments : classifies
    Shipments ||--o{ ShipmentItems : contains
    Shipments ||--o{ TrackingEvents : records

    Customers {
        int CustomerID PK
        nvarchar CustomerName
        varchar Email UK
        varchar Phone UK
        varchar CustomerType
    }
    Warehouses {
        int WarehouseID PK
        varchar WarehouseCode UK
        nvarchar WarehouseName
        int Capacity
    }
    DeliveryPartners {
        int PartnerID PK
        nvarchar PartnerName UK
        varchar VehicleType
        decimal Rating
    }
    ServiceTypes {
        int ServiceTypeID PK
        varchar ServiceName UK
        decimal BaseCharge
        decimal RatePerKg
        tinyint PromisedDays
    }
    Shipments {
        int ShipmentID PK
        varchar TrackingNumber UK
        int CustomerID FK
        int WarehouseID FK
        int PartnerID FK
        int ServiceTypeID FK
        datetime2 BookingDate
        date PromisedDeliveryDate
        datetime2 DeliveredDate
        varchar ShipmentStatus
        decimal ShippingCharge
    }
    ShipmentItems {
        int ItemID PK
        int ShipmentID FK
        nvarchar ItemName
        int Quantity
        decimal UnitWeightKg
    }
    TrackingEvents {
        int EventID PK
        int ShipmentID FK
        varchar EventStatus
        datetime2 EventTime
    }
```

## SQL concepts demonstrated

| Concept | Where |
|---|---|
| SELECT, WHERE, ORDER BY, DISTINCT, TOP, CASE, date functions | `queries/06_basic_queries.sql` |
| Aggregates, GROUP BY, HAVING | `queries/07_aggregate_queries.sql` |
| INNER, LEFT, RIGHT and multi-table joins | `queries/08_joins.sql` |
| Subqueries, correlated subqueries, CTEs | `queries/09_subqueries_ctes.sql` |
| ROW_NUMBER, RANK, DENSE_RANK, PARTITION BY, running total | `queries/10_window_functions.sql` |
| LAG, NOT EXISTS, conditional aggregation | `queries/11_business_analysis.sql` |
| Constraints (PK, FK, UNIQUE, CHECK, DEFAULT) | `database/02_create_tables.sql` |
| Indexes and views | `database/04_create_indexes.sql`, `database/05_create_views.sql` |

## Business questions and insights

Delay calculations use a fixed reporting date of **1 December 2026**, so results do not change from day to day.

| Question | Finding in the synthetic data |
|---|---|
| Top customer | Diya Nair, 10 shipments |
| Highest success rate | Six partners are at 100%, with 3 to 13 completed shipments each, so sample size matters |
| Busiest warehouse | Mumbai Gateway Hub, 26 shipments (28.89%) |
| Average delivery time | 3.84 days |
| Delayed shipments | 17: 12 delivered late and 5 still open |
| Monthly trend | Peak of 19 bookings in May 2026 (random data, not evidence of seasonality) |
| Most popular service | Express, 31 shipments |
| Customers with no shipments | 4 |
| Best partner | SkyBridge Cargo (score 100, 13 completed shipments; tie broken by volume) |
| Shipping revenue | 33,469.75 recognised (INR), from delivered shipments only |

Business logic for each query is explained in [docs/business_questions.md](docs/business_questions.md).

## Installation and execution

1. Install [SQL Server](https://www.microsoft.com/sql-server/sql-server-downloads) (Developer or Express edition).
2. Install Visual Studio Code and the **SQL Server (mssql)** extension (`ms-mssql.mssql`).
3. Open this folder in VS Code and connect to your server (for example `localhost` or `localhost\SQLEXPRESS`). For a local server with a self-signed certificate, enable **Trust server certificate**.
4. Open each script, run it with **Ctrl+Shift+E** (Cmd+Shift+E on macOS), in this order:
   - `database/01` to `database/05`
   - `queries/06` to `queries/12`
   - optionally `tests/constraint_tests.sql`

Alternatively, run `ShipSmart_Full_Script.sql` once, or from a terminal with Windows authentication:

```bash
sqlcmd -S localhost -E -C -b -i ShipSmart_Full_Script.sql
```

Re-running the table script **drops and recreates the ShipSmart tables**. The scripts target a local or self-hosted SQL Server; Azure SQL Database does not support switching databases with `USE`.

## Verification status

- **Not yet executed on Microsoft SQL Server.**
- The `.sql` files were parsed with SQLFluff's T-SQL dialect with no unparsable sections.
- Queries 06 to 12 and the views were translated to DuckDB and run against the sample data. All 15 data checks passed there.
- Constraints, indexes and `tests/constraint_tests.sql` were not exercised by that emulation.

Use [docs/validation_checklist.md](docs/validation_checklist.md) to confirm the project on SQL Server, then update this section.

## Sample outputs

These come from the DuckDB emulation; SQL Server formatting can differ.

**Shipments by status**

| ShipmentStatus | ShipmentCount |
|---|---|
| Delivered | 72 |
| Returned | 7 |
| Cancelled | 4 |
| In Transit | 4 |
| Booked | 1 |
| Out for Delivery | 1 |
| Picked Up | 1 |

**Warehouse workload**

| WarehouseName | ShipmentCount | SharePct |
|---|---|---|
| Mumbai Gateway Hub | 26 | 28.89 |
| Bengaluru Tech Park Hub | 20 | 22.22 |
| Chennai Central Hub | 19 | 21.11 |
| Hyderabad Distribution Centre | 12 | 13.33 |
| Delhi North Hub | 9 | 10.00 |
| Kolkata East Hub | 4 | 4.44 |

**Most delayed shipments**

| TrackingNumber | ShipmentStatus | PromisedDeliveryDate | DeliveredDate | DaysLate |
|---|---|---|---|---|
| SS202600022 | Picked Up | 2026-04-19 | NULL | 226 |
| SS202600057 | In Transit | 2026-08-13 | NULL | 110 |
| SS202600073 | In Transit | 2026-10-09 | NULL | 53 |
| SS202600079 | In Transit | 2026-11-09 | NULL | 22 |
| SS202600027 | Delivered | 2026-05-06 | 2026-05-10 13:00:00 | 4 |

**Revenue (INR)**

| RecognisedRevenue | OpenValue | ReturnedOrCancelledValue | TotalBookedValue |
|---|---|---|---|
| 33469.75 | 3274.50 | 4744.00 | 41488.25 |

More in [outputs/expected_outputs.md](outputs/expected_outputs.md).

## Future enhancements

- Stored procedures for booking a shipment and adding tracking events in one transaction
- A trigger or procedure to keep shipment status in step with tracking events
- Multiple delivery legs and partner reassignment history
- Payments, refunds and invoicing tables
- A Power BI dashboard on top of the views
- A delay-risk prediction model in Python, once suitable real data exists
