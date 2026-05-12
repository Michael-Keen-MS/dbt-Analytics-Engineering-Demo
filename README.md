# dbt Analytics Engineering Demo

Production-style dbt analytics engineering project using DuckDB as the warehouse. Models a SaaS subscription business with a proper layered architecture (staging views → intermediate views → mart tables), covering MRR tracking, cohort retention, and customer health scoring.

Built to demonstrate analytics engineering craft: clean separation of concerns, testable models at every layer, realistic seed data, and documentation throughout.

---

## Overview

The project simulates the data stack for a B2B SaaS company with 200 customers across five industry verticals. Source data covers customer records, subscription history (including upgrades, downgrades, and churn), and a behavioral event stream. Transformation logic produces the finance and customer success reporting layer used by revenue and CS teams.

Key business questions the models answer:
- What does MRR look like month-over-month (new, expansion, contraction, churn)?
- How do cohorts retain over their first 12 months?
- Which customers are at risk of churning, and who owns them?

---

## Data Model

```
Seeds (raw)       Staging (views)           Intermediate (views)            Marts (tables)
-----------       ---------------           --------------------            --------------
customers    -->  stg_customers        -->  int_subscription_periods  -->  fct_mrr
subscriptions --> stg_subscriptions   -->  int_customer_activity     -->  fct_revenue_summary
events       -->  stg_events                                          -->  fct_cohort_retention
                                                                      -->  dim_customers
```

All staging models are views (cheap, always current). Intermediate models join and aggregate — also views. Mart models are materialized as tables for query performance.

---

## Models

| Model | Layer | Materialization | Description |
|---|---|---|---|
| `stg_customers` | Staging | View | Clean customer records with `customer_age_days` derived column |
| `stg_subscriptions` | Staging | View | Clean subscriptions with `is_active`, `subscription_length_days`, `annual_contract_value` |
| `stg_events` | Staging | View | Clean events with `event_month` date truncation |
| `int_subscription_periods` | Intermediate | View | Customers joined to subscriptions; adds tenure and period metrics |
| `int_customer_activity` | Intermediate | View | Events aggregated to customer-month grain with activity counts |
| `fct_mrr` | Marts / Finance | Table | Monthly MRR movement: new, expansion, contraction, churned, net new, total |
| `fct_revenue_summary` | Marts / Finance | Table | Customer-level revenue rollup with current and lifetime metrics |
| `fct_cohort_retention` | Marts / Customer Success | Table | Monthly cohort retention at 0–12 months out with retention rate |
| `dim_customers` | Marts / Customer Success | Table | Customer 360 with health score (High/Medium/Low) and churn risk tier |

---

## Tests

58 data tests cover the full model graph:

- **Primary keys** (`unique` + `not_null`): all fact and dimension models
- **Accepted values**: plan tiers, subscription statuses, payment statuses, industry, region, employee tier, health score, churn risk tier
- **Referential integrity**: subscriptions → customers foreign key relationship
- **Not null**: all business-critical columns at source and mart layers

Tests run against both the source tables and the mart models, catching data quality issues before they reach reports.

---

## Setup & Running

```bash
# Clone the repo
git clone https://github.com/Michael-Keen-MS/dbt-Analytics-Engineering-Demo.git
cd dbt-Analytics-Engineering-Demo

# Install dbt with DuckDB adapter
pip install dbt-duckdb

# Install dbt packages (dbt_utils)
dbt deps --profiles-dir .

# Generate seed data (optional — CSVs are already committed)
python generate_seeds.py

# Load seed CSVs into DuckDB
dbt seed --profiles-dir .

# Build all models
dbt run --profiles-dir .

# Run all 58 tests
dbt test --profiles-dir .

# Generate and view documentation with lineage DAG
dbt docs generate --profiles-dir .
dbt docs serve --profiles-dir .
```

No external warehouse or credentials needed — DuckDB runs entirely in-process as a local file (`saas_demo.duckdb`).

---

## Analyses

`analyses/churn_investigation.sql` — an ad hoc query (not a model) that identifies at-risk customers: active subscriptions with payment issues or no product engagement in the last 30 days, sorted by MRR at risk. Used to generate CSM outreach lists.

---

## Tech Stack

| Tool | Role |
|---|---|
| **dbt-core 1.11** | Transformation framework, testing, documentation |
| **dbt-duckdb 1.10** | DuckDB adapter for dbt |
| **DuckDB 1.5** | Embedded analytical database — zero-infrastructure warehouse |
| **Python 3.11** | Seed data generation (`generate_seeds.py`) |
| **SQL** | All transformation logic |
