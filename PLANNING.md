# PLANNING.md — dbt Analytics Engineering Demo

## Project Summary

A production-style dbt analytics engineering project using DuckDB as the warehouse backend. Models a SaaS subscription business across a full layered architecture — staging, intermediate, and marts — with MRR tracking, cohort retention analysis, and customer health scoring. Built to demonstrate analytics engineering craft that is central to Michael Keen's skill set but previously absent from his GitHub portfolio.

---

## Problem Statement

Analytics engineering is one of the most in-demand skills in modern data teams, yet it is nearly impossible to demonstrate in a portfolio without access to a company's proprietary cloud warehouse. DuckDB solves this: it runs fully in-process with no server, no credentials, and no cost, making a production-quality dbt project fully reproducible on any machine. This project shows the complete analytics engineering workflow — data modeling, layered transformations, testing, and documentation — using only open-source tooling.

---

## Goals

| Goal | Success Metric |
|------|---------------|
| Demonstrate layered dbt architecture | Three distinct layers: staging → intermediate → marts |
| Production-quality test coverage | All PKs tested for unique + not_null; all categoricals tested for accepted_values |
| Real business logic, not toy queries | MRR movement (new/expansion/contraction/churn), cohort retention curves, customer health scoring |
| Fully reproducible locally | `dbt seed && dbt run && dbt test` passes on a clean clone with no external dependencies |
| dbt best practices throughout | Proper `schema.yml`, source definitions, macros, materialization strategy |

---

## Target Audience

- **Hiring managers for analytics engineering roles** (Anthropic ADE, any dbt-first data team) evaluating data modeling depth
- **Technical interviewers** assessing SQL quality, test discipline, and layered architecture understanding
- **Data engineering peers** evaluating naming conventions, documentation habits, and schema design

---

## Functional Requirements

### Seed Data
- [ ] `customers.csv` — 200 rows; company_name, industry, employee_count_tier, signup_date, csm_owner, region
- [ ] `subscriptions.csv` — 250 rows; plan_tier (Starter/Growth/Business/Enterprise), MRR by tier, start/end dates, status, payment_status
- [ ] `events.csv` — 1,000 rows; login, feature_used, support_ticket, payment_failed, api_call event types
- [ ] Realistic distributions: churned subs have end_dates; upgrades/downgrades have consistent MRR changes

### Staging Layer (views)
- [ ] `stg_customers` — clean + rename columns, add `customer_age_days`
- [ ] `stg_subscriptions` — clean + add `is_active`, `subscription_length_days`, `annual_contract_value`
- [ ] `stg_events` — clean + add `event_month` date trunc

### Intermediate Layer (views)
- [ ] `int_subscription_periods` — customers joined to subscriptions, `months_as_customer`, `total_mrr`
- [ ] `int_customer_activity` — events aggregated per customer per month with all event type counts

### Marts Layer (tables)
- [ ] `fct_mrr` — monthly MRR snapshot: new_mrr, expansion_mrr, contraction_mrr, churned_mrr, net_new_mrr, total_mrr
- [ ] `fct_revenue_summary` — customer-level revenue with total_mrr, total_acv, months_active, plan_tier, status
- [ ] `fct_cohort_retention` — monthly cohort × months_since_signup retention rate table
- [ ] `dim_customers` — customer dimension with current sub info, health_score, churn_risk_tier

### Testing
- [ ] unique + not_null on all primary keys
- [ ] accepted_values on all categorical columns
- [ ] relationships test: subscriptions.customer_id → customers.customer_id
- [ ] Minimum 50 tests total; 0 failures on `dbt test`

### Documentation
- [ ] `_sources.yml` for all seed sources
- [ ] `_schema.yml` for all mart models with column descriptions
- [ ] `dbt_project.yml` with materialization strategy per layer
- [ ] `analyses/churn_investigation.sql` — at-risk customer identification query

---

## Technical Requirements

- Python 3.9+
- `dbt-duckdb>=1.8.0` — dbt adapter for DuckDB
- `duckdb>=0.10.0` — in-process analytical database
- No cloud warehouse, no credentials, no cost
- All seed data committed to repo — no external data sources
- Generated `saas_demo.duckdb` file excluded via `.gitignore`

---

## Out of Scope (v1)

- Incremental materializations (full refresh only)
- dbt snapshots / SCD Type 2 history
- Exposure definitions
- CI/CD pipeline (GitHub Actions dbt run on PR)
- Streamlit or BI tool connection

---

## Development Phases

### Phase 1 — Core (complete)
- [x] Synthetic seed data generation (customers, subscriptions, events)
- [x] Staging layer (3 models)
- [x] Intermediate layer (2 models)
- [x] Marts layer (4 models: fct_mrr, fct_revenue_summary, fct_cohort_retention, dim_customers)
- [x] Schema YML with 58 passing tests
- [x] Macros, analyses, .gitignore
- [x] README with model lineage diagram and setup instructions

### Phase 2 — Depth (future)
- [ ] Incremental `fct_mrr` model (append-only, not full refresh)
- [ ] dbt snapshots on `dim_customers` for SCD Type 2 churn history
- [ ] GitHub Actions: `dbt build` on every PR to `main`
- [ ] Exposures: define downstream BI consumers in `schema.yml`

### Phase 3 — Visualization (future)
- [ ] Connect DuckDB to Evidence.dev or Streamlit for live dashboard
- [ ] Cohort retention heatmap rendered from `fct_cohort_retention`
- [ ] MRR waterfall chart rendered from `fct_mrr`

---

## Dependencies

| Dependency | Version | Purpose |
|---|---|---|
| `dbt-duckdb` | >=1.8.0 | dbt adapter — runs models against DuckDB |
| `duckdb` | >=0.10.0 | In-process analytical warehouse |
| `pandas` | >=2.0.0 | Seed data generation |
| `numpy` | >=1.24.0 | Realistic distribution generation |

---

## Notes

- `null_string: ""` is set in seeds `_schema.yml` so DuckDB treats empty strings as NULL during load — required for DATE-typed columns with optional end dates
- All `accepted_values` tests use the dbt 1.11+ `arguments:` key format to avoid deprecation warnings
- Materialization strategy: staging + intermediate as views (cheap, no storage), marts as tables (query performance for BI consumers)
- The `churn_investigation.sql` analysis is an ad-hoc query, not a model — demonstrates the distinction between production marts and exploratory analysis