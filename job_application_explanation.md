# Explaining the project in applications and interviews

Use these only after you have run the project on SQL Server and understand the code. Change the wording to match what you did, including any help you used to build it.

## Resume entry
**ShipSmart-SQL: Logistics and Shipment Management System** (Microsoft SQL Server, T-SQL)
- Built a 7-table relational database with primary, foreign, unique, check and default constraints, loaded with synthetic data (90 shipments, 500+ tracking events).
- Wrote queries using joins, correlated subqueries, CTEs and window functions to analyse delivery success, delays, monthly trends and revenue.
- Added views, indexes and 15 data validation checks.

## Application paragraph
ShipSmart-SQL is a portfolio project that models a courier company's operations in SQL Server. I used it to practise turning business questions, such as which shipments are delayed or which partner performs best, into clear SQL, and to think about data quality through constraints and validation queries. The data is synthetic. As an AI and Data Science student, I see this kind of well-structured data as the starting point for analytics and prediction work.

## 60-second interview answer
"ShipSmart manages shipments from booking to delivery. Shipments is the central table, linked to customers, warehouses, partners and service types, with items and tracking events as child tables. Constraints stop invalid data, for example a shipment cannot be marked Delivered without a delivery date. I then answered business questions such as success rate, delays and revenue. One thing I learned is that definitions matter: success rate only counts delivered and returned shipments, and revenue only counts delivered ones."

## Likely questions

**Why separate ShipmentItems from Shipments?** A shipment has many items. A separate table avoids repeating columns and keeps the design normalised.

**WHERE vs HAVING?** WHERE filters rows before grouping; HAVING filters groups (see A03).

**RANK, DENSE_RANK, ROW_NUMBER?** For values 10, 10, 8: RANK gives 1, 1, 3; DENSE_RANK 1, 1, 2; ROW_NUMBER 1, 2, 3.

**Why NOT EXISTS instead of NOT IN?** If the NOT IN subquery returns a NULL, no rows match.

**Why index foreign keys?** SQL Server does not do it automatically, and these columns are used in joins. Indexes cost extra storage and slower writes.

**Did the indexes make it faster?** With data this small you cannot show a meaningful gain, and the optimiser may scan anyway. They reflect expected access patterns; I would check execution plans on larger data.

**What is denormalised here?** Total weight, charge and status are stored. Checks V09 to V11 detect inconsistencies.

**What are the limitations?** Synthetic data, one partner per shipment, no payments table, no stored procedures or concurrency handling, and calendar days rather than working days.

**Why is the date fixed at 1 December 2026?** So delay results are reproducible. A live system would use GETDATE().

**How does the "best partner" score work?** Equal weights of success and on-time rate, with at least five completed shipments. The weights are an assumption, and small samples make ties likely.
