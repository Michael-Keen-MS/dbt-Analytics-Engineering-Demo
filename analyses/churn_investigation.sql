/*
    Analysis: At-Risk Customer Identification
    ==========================================
    Purpose:
        Identifies customers at elevated churn risk based on two signals:
          1. Active subscription with payment_status = 'past_due' or 'failed'
          2. Active subscription with no product engagement in the last 30 days

        Use this analysis to generate a prioritized outreach list for the
        Customer Success team. Sort by mrr_at_risk descending to focus
        on highest-revenue accounts first.

    Refreshed: ad hoc (run on demand, not a scheduled model)
    Output: one row per at-risk customer with context for CSM outreach
*/

with active_customers as (

    select
        customer_id,
        company_name,
        industry,
        employee_count_tier,
        region,
        csm_owner,
        current_plan_tier,
        current_mrr,
        current_acv,
        payment_status,
        health_score,
        churn_risk_tier,
        last_event_date,
        days_since_last_event,
        logins_last_90d,
        had_recent_payment_failure,
        events_last_90d

    from {{ ref('dim_customers') }}
    where is_active = true

),

at_risk as (

    select
        *,

        -- flag the specific risk signal(s) present
        case
            when payment_status in ('past_due', 'failed')
             and (days_since_last_event is null or days_since_last_event >= 30)
                then 'Payment Issue + Low Engagement'
            when payment_status in ('past_due', 'failed')
                then 'Payment Issue'
            when days_since_last_event is null or days_since_last_event >= 30
                then 'Low Engagement'
            else null
        end as risk_signal

    from active_customers
    where
        payment_status in ('past_due', 'failed')
        or days_since_last_event is null
        or days_since_last_event >= 30

)

select
    customer_id,
    company_name,
    industry,
    employee_count_tier,
    region,
    csm_owner,
    current_plan_tier,
    current_mrr                             as mrr_at_risk,
    current_acv                             as acv_at_risk,
    payment_status,
    health_score,
    churn_risk_tier,
    risk_signal,
    last_event_date,
    days_since_last_event,
    logins_last_90d,
    had_recent_payment_failure

from at_risk

order by
    -- prioritize: payment failures first, then by MRR at risk
    case when payment_status in ('past_due', 'failed') then 0 else 1 end,
    mrr_at_risk desc
