{{
    config(
        materialized='table'
    )
}}

/*
    Customer-level revenue summary.
    One row per customer showing their lifetime and current subscription metrics.
*/

with subs as (

    select * from {{ ref('int_subscription_periods') }}

),

-- latest active subscription per customer (or most recent if churned)
ranked_subs as (

    select
        *,
        row_number() over (
            partition by customer_id
            order by
                is_active desc,
                subscription_start_date desc
        ) as sub_rank

    from subs

),

current_sub as (

    select * from ranked_subs where sub_rank = 1

),

-- lifetime aggregates across all subscriptions
lifetime_metrics as (

    select
        customer_id,
        count(distinct subscription_id)     as total_subscriptions,
        sum(mrr)                            as lifetime_mrr_sum,
        sum(annual_contract_value)          as lifetime_acv_sum,
        min(subscription_start_date)        as first_subscription_date,
        max(coalesce(subscription_end_date, current_date))
                                            as last_activity_date,
        max(mrr)                            as peak_mrr,
        sum(subscription_months)            as total_months_active

    from subs
    group by 1

),

final as (

    select
        cs.customer_id,
        cs.company_name,
        cs.industry,
        cs.employee_count_tier,
        cs.region,
        cs.csm_owner,
        cs.signup_date,

        -- current subscription details
        cs.subscription_id              as current_subscription_id,
        cs.plan_tier                    as current_plan_tier,
        cs.mrr                          as current_mrr,
        cs.annual_contract_value        as current_acv,
        cs.status                       as subscription_status,
        cs.payment_status,
        cs.is_active,

        -- lifetime metrics
        lm.total_subscriptions,
        lm.lifetime_mrr_sum,
        lm.lifetime_acv_sum,
        lm.peak_mrr,
        lm.total_months_active,
        lm.first_subscription_date,
        lm.last_activity_date

    from current_sub cs
    inner join lifetime_metrics lm
        on cs.customer_id = lm.customer_id

)

select * from final
