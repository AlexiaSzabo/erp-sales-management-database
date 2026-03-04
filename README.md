# ERP Sales Management Database

A mini ERP-style sales management database implemented in **Microsoft SQL Server using T-SQL**.

The project simulates a simplified business system for managing:
- clients
- sales agents
- products
- invoices
- invoice line items
- stock management

## Features

- Relational database design with normalized tables
- Primary keys and foreign key constraints
- Unique indexes to prevent duplicate invoice lines
- Stored procedures for:
  - adding or updating invoice products
  - posting invoices
- Trigger for automatic stock management
- Validation logic for business rules
- Views for reporting
- Table-valued function for monthly sales statistics

## Database Structure

Main tables included in the system:

- `Clienti`
- `AgentVanzare`
- `Produse`
- `Facturi`
- `FacturiProduse`

## Business Logic

The database implements several business rules:

- A product cannot appear twice on the same invoice
- Invoice line numbers must be unique per invoice
- Products cannot be added to invoices that are not in **Draft** status
- Stock is automatically decreased when products are added to an invoice
- Insufficient stock triggers a rollback

## Technologies Used

- Microsoft SQL Server
- T-SQL
- Stored Procedures
- Triggers
- Views
- Table-Valued Functions

## File

`GestiuneVanzari.sql` – contains the full database schema, procedures, triggers, views and tests.
