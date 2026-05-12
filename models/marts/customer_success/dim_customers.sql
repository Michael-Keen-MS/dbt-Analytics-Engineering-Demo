{{
    config(
        materialized='table'
    )
}}

/*
    Customer dimension table.

    One row per customer with:
    - Current subscription info
    - Engagement metrics (last 90 days)
    - Health score (High / Medium / Low)
    - Churn risk tier (Low / Medium / High)
*/

with customers as (

    select * from {{ ref('stg_customers') }}

),

revenue as (

    select * from {{ ref('fct_revenue_summary') }}

),

-- latest activity per customer across all time
latest_activity as (

    select
        customer_id,
        max(last_event_date)    as last_event_date,
        sum(total_events)       as lifetime_events,
        sum(login_count)        as lifetime_logins,
        sum(feature_usage_count) as lifetime_feature_uses,
        sum(support_ticket_count) as lifetime_support_tickets

    from {{ ref('int_customer_activity') }}
    group by 1

),

-- recent activity: last 90 days
recent_activity as (

    select
        customer_id,
        sum(total_events)       as events_last_90d,
        sum(login_count)        as logins_last_90d,
        max(has_payment_failure) as had_recent_payment_failure

    from {{ ref('int_customer_activity') }}
    where event_month >= date_trunc('month', current_date - interval '90 days')
    group by 1

),

enriched as (

    select
        c.customer_id,
        c.company_name,
        c.industry,
        c.employee_count_tier,
        c.region,
        c.csm_owner,
        c.signup_date,
        c.customer_age_days,

        -- subscription context
        r.current_subscription_id,
        r.current_plan_tier,
        r.current_mrr,
        r.current_acv,
        r.subscription_status,
        r.payment_status,
        r.is_active,
        r.total_subscriptions,
        r.total_months_active,

        -- activity context
        coalesce(la.last_event_date, null)          as last_event_date,
        coalesce(la.lifetime_events, 0)             as lifetime_events,
        coalesce(la.lifetime_logins, 0)             as lifetime_logins,
        coalesce(la.lifetime_feature_uses, 0)       as lifetime_feature_uses,
        coalesce(la.lifetime_support_tickets, 0)    as lifetime_support_tickets,
        coalesce(ra.events_last_90d, 0)             as events_last_90d,
        coalesce(ra.logins_last_90d, 0)             as logins_last_90d,
        coalesce(ra.had_recent_payment_failure, 0)  as had_recent_payment_failure,

        -- days since last event (null if no events)
        date_diff('day', la.last_event_date, current_date)
                                                    as days_since_last_event

    from customers c
    left join revenue r         on c.customer_id = r.customer_id
    left join latest_activity la on c.customer_id = la.customer_id
    left join recent_activity ra on c.customer_id = ra.customer_id

),

scored as (

    select
        *,

        -- Health Score logic:
        --   High:   active + current payment + login in last 30d
        --   Low:    past_due/failed OR no events in 60+ days OR churned
        --   Medium: everything else
        case
            when is_active = false
                then 'Low'
            when payment_status in ('past_due', 'failed')
                then 'Low'
            when days_since_last_event is null or days_since_last_event >= 60
                then 'Low'
            when is_active = true
                and payment_status = 'current'
                and days_since_last_event <= 30
                and logins_last_90d >= 3
                then 'High'
            else 'Medium'
        end                     as health_score,

        -- Churn Risk Tier:
        --   High:   payment failure + low engagement, or past_due
        --   Low:    active + high engagement + current payment
        --   Medium: everything in between
        case
            when is_active = false
                then 'High'
            when payment_status in ('past_due', 'failed')
                and (days_since_last_event >= 30 or days_since_last_event is null)
                then 'High'
            when payment_status in ('past_due', 'failed')
                then 'Medium'
            when is_active = true
                and payment_status = 'current'
                and days_since_last_event <= 14
                and logins_last_90d >= 5
                then 'Low'
            when is_active = true
                and days_since_last_event is null
                then 'Medium'
            when is_active = true
                and days_since_last_event >= 45
                then 'Medium'
            else 'Low'
        end                     as churn_risk_tier

    from enriched

)

select * from scored
