{{
    config(
        materialized='view'
    )
}}

/*
    Joins customers to their subscriptions to produce one row per
    subscription period with enriched customer context.
*/

with customers as (

    select * from {{ ref('stg_customers') }}

),

subscriptions as (

    select * from {{ ref('stg_subscriptions') }}

),

joined as (

    select
        s.subscription_id,
        s.customer_id,
        c.company_name,
        c.industry,
        c.employee_count_tier,
        c.region,
        c.csm_owner,
        c.signup_date,
        s.plan_tier,
        s.mrr,
        s.annual_contract_value,
        s.start_date                                        as subscription_start_date,
        s.end_date                                          as subscription_end_date,
        s.status,
        s.payment_status,
        s.is_active,
        s.subscription_length_days,

        -- how long this customer has been with us at subscription start
        date_diff('month', c.signup_date, s.start_date)    as months_as_customer_at_start,

        -- total months on this subscription (open-ended = through today)
        date_diff(
            'month',
            s.start_date,
            coalesce(s.end_date, current_date)
        )                                                   as subscription_months

    from subscriptions s
    inner join customers c
        on s.customer_id = c.customer_id

)

select * from joined
