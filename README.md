# dbt Analytics Engineering Demo

Production-style dbt analytics engineering project using DuckDB as the warehouse. Models a SaaS subscription business with a proper layered architecture (staging → intermediate → marts), covering MRR tracking, cohort retention, and customer health scoring.

> **Note:** Development work is on the `dev` branch. See that branch for the full implementation.

## Tech Stack

- **dbt-core** — transformation framework with layered model architecture
- **DuckDB** — embedded analytical database (zero-infrastructure warehouse)
- **Python** — seed data generation
- **SQL** — all transformation logic
