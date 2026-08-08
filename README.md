# Subscription Revenue Reconciliation Pipeline

A dbt + DuckDB pipeline that automates a common financial operations task: reconciling a monthly batch of billing transactions against a master ledger of customer subscriptions and recurring revenue.

## Business Problem

Finance and operations teams rely on a master ledger to track recurring revenue, active subscriptions, and billing periods. Every month, they receive a batch of new invoices. The reconciliation process involves taking this monthly batch and using it to update the master ledger:

* Updating existing customers with their latest billing activity and dates.
* Carrying forward customers who were not billed this month without altering their historical data.
* Inserting brand-new customers who appear in the invoices but are not yet in the ledger.

This is a task I tackled in my previous role. Due to tool constraints at the time, I had to solve it entirely within the Microsoft ecosystem. I built the reconciliation as a large Excel workbook driven by complex Power Query transformations and `LET` formulas.

While it successfully automated the immediate manual bottleneck, I recognized the architectural limitations of that approach. Spreadsheet-based pipelines lack auditability, scale poorly, and are highly susceptible to silent parsing failures when source data formats inevitably change.

## Engineering Solution

This project is a modern reimplementation of that exact reconciliation workflow. It translates fragile spreadsheet logic into a version-controlled, testable SQL pipeline using dbt and DuckDB.

The pipeline:

* Replaces brittle text formulas with robust SQL `REGEXP_EXTRACT` parsing.
* Replaces manual cross-referencing with an automated `FULL OUTER JOIN`.
* Handles existing customers, carry-forward records, and new customers in a single reconciliation process.
* Enforces consistent data types before reconciliation.
* Produces a rebuilt financial ledger in seconds.
* Makes every transformation step visible and auditable through dbt model lineage.

## Technical Architecture

The project follows a Medallion Architecture with three logical layers:

```text
                         RAW LAYER
                            |
              +-------------+-------------+
              |                           |
              v                           v
        raw_invoices                 raw_ledger
              |                           |
              v                           |
       STAGING LAYER                      |
              |                           |
              v                           |
        stg_invoices                      |
              |                           |
              v                           |
     INTERMEDIATE LAYER                   |
              |                           |
              v                           |
  int_parsed_invoice_lines                |
              |                           |
              v                           |
     Aggregate per customer               |
              |                           |
              +-------------+-------------+
                            |
                            v
                  FULL OUTER JOIN
                            |
                            v
                    MART LAYER
                            |
                            v
             fct_monthly_revenue_ledger
```

### Data Flow

```text
raw_invoices
    |
    v
stg_invoices
    |
    v
int_parsed_invoice_lines
    |
    v
Aggregate invoices per customer
    |
    +----------------------+
                           |
                           v
raw_ledger ------------> FULL OUTER JOIN
                           |
                           v
              fct_monthly_revenue_ledger
```

## Key Concepts Demonstrated

### 1. Unstructured Text Parsing

The source invoice data contains a pipe-delimited `billing_details` field containing multiple financial components.

The intermediate model uses SQL regular expressions to extract individual components into structured numeric fields:

* `base_charge`
* `late_charge`
* `discount_amount`
* `sales_tax`

This transforms unstructured billing information into data that can be reliably aggregated and reconciled.

### 2. SCD Type 1-Style Updates

The final reconciliation uses `COALESCE` to determine whether current-month invoice data or existing ledger data should be retained.

This allows the pipeline to:

* Update existing customers with their latest billing activity.
* Carry forward customers who were not billed during the current month.
* Preserve historical values for dormant customers.
* Insert records for newly appearing customers.

### 3. Set-Based Reconciliation

A `FULL OUTER JOIN` is used to reconcile the invoice batch against the existing master ledger.

This allows the pipeline to identify three scenarios:

| Scenario          | Invoice Record | Ledger Record | Action                           |
| ----------------- | -------------: | ------------: | -------------------------------- |
| Existing customer |            Yes |           Yes | Update with current billing data |
| Dormant customer  |             No |           Yes | Carry forward existing record    |
| New customer      |            Yes |            No | Insert new customer              |

This approach avoids the duplicate-record and missing-record problems that can occur with manual spreadsheet reconciliation.

### 4. Data Type Enforcement

The pipeline explicitly casts `customer_id` to `INTEGER` before reconciliation.

This prevents the common text-versus-number mismatch that can cause failed lookups and incorrect joins in manual Excel-based processes.

### 5. Financial Precision

Financial amounts are handled using appropriate numeric types rather than floating-point representations where possible. This helps prevent precision issues such as unexpected decimal values caused by binary floating-point arithmetic.

## Core Models

| Model                            | Layer        | Purpose                                                                                                                                       |
| -------------------------------- | ------------ | --------------------------------------------------------------------------------------------------------------------------------------------- |
| `stg_invoices.sql`               | Staging      | Casts raw strings to proper dates and integers and standardizes column names.                                                                 |
| `int_parsed_invoice_lines.sql`   | Intermediate | Uses `REGEXP_EXTRACT` to parse the free-text billing string into structured financial components and calculates `net_total`.                  |
| `fct_monthly_revenue_ledger.sql` | Mart         | Aggregates parsed invoices per customer and uses a `FULL OUTER JOIN` against the prior master ledger to produce the updated monthly snapshot. |

## Reconciliation Logic

At a high level, the final model performs the following process:

```text
Monthly Invoice Batch
        |
        v
Parse Billing Details
        |
        v
Calculate Financial Components
        |
        v
Aggregate by Customer
        |
        v
                 Existing Master Ledger
                         |
                         v
              +----------------------+
              |    FULL OUTER JOIN   |
              +----------------------+
                         |
             +-----------+-----------+
             |           |           |
             v           v           v
          Updated     Carried       New
         Customers    Forward    Customers
             |           |           |
             +-----------+-----------+
                         |
                         v
              Monthly Revenue Ledger
```

## Project Structure

```text
subscription-revenue-reconciliation/
│
├── models/
│   ├── staging/
│   │   └── stg_invoices.sql
│   │
│   ├── intermediate/
│   │   └── int_parsed_invoice_lines.sql
│   │
│   └── marts/
│       └── fct_monthly_revenue_ledger.sql
│
├── generate_data.py
├── export_data.py
├── requirements.txt
├── dbt_project.yml
└── README.md
```

## Getting Started

This project uses an isolated Python environment and runs entirely locally.

### 1. Install Dependencies

```bash
pip install -r requirements.txt
```

### 2. Generate Synthetic Raw Data

This creates the local DuckDB database and populates it with synthetic invoice and ledger data.

```bash
python generate_data.py
```

### 3. Run the dbt Pipeline

```bash
dbt run
```
### 4. Run data quality tests

```bash
dbt test
```

### 5. Export the Resulting Tables

The resulting tables can be exported to CSV for inspection and review.

```bash
python export_data.py
```

## Engineering Trade-offs and Limitations

### Full Refresh vs. Incremental Processing

This pipeline currently uses a full-refresh strategy.

Because the master ledger represents a monthly snapshot that must reconcile historical records with current-month activity, rebuilding the ledger from the source data is safer and easier to audit at this scale.

For a substantially larger production workload, an incremental strategy could be introduced with appropriate safeguards around historical records and late-arriving data.

### Parser Vocabulary

The regex parser currently matches a fixed vocabulary of charge-type keywords, including:

* `subscription`
* `late fee`
* `discount`
* `tax`

An unrecognized charge type currently contributes zero to the calculated total rather than raising a hard error.

This is a deliberate limitation of the current implementation and represents an area for future improvement.

### Synthetic Data

All data in this repository is 100% synthetic and generated by `generate_data.py`.

No proprietary or production data is included. This allows the project to demonstrate the engineering approach while respecting confidentiality and NDA obligations.

## Next Steps

Planned improvements include:

### dbt Tests

Add standard data quality tests such as:

* `not_null`
* `unique` on `customer_id`
* `accepted_values` on `account_status`

### Reconciliation Check

Add a dbt test that verifies parsed financial components reconcile to a known invoice total.

For example:

```text
base_charge
+ late_charge
- discount_amount
+ sales_tax
----------------
= invoice_total
```

This would help detect silent regex failures or previously unseen billing component types.

### Parser Validation

Instead of allowing unrecognized charge types to silently contribute zero, introduce validation that flags unexpected billing components for investigation.

### dbt Documentation and Lineage

Generate and host dbt documentation to provide a visual representation of the transformation DAG and improve model-level auditability.

## Why This Project

The goal of this project is not simply to demonstrate SQL syntax or dbt features. It is a practical re-engineering exercise based on a real financial operations workflow.

The original process solved an immediate business problem using Excel, Power Query, and complex formulas. This implementation explores how the same business logic can be redesigned as a maintainable data pipeline with:

* Version-controlled transformations
* Reproducible execution
* Automated reconciliation
* Explicit data types
* Testable business logic
* Transparent transformation lineage
* A clear separation between raw, staging, intermediate, and mart layers

The project demonstrates how a spreadsheet-based operational workflow can be translated into a more scalable and auditable modern data engineering architecture.
