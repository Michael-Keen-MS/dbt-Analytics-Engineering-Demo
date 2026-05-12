{{
    config(
        materialized='view'
    )
}}

/*
    Aggregates event data to customer-month grain.
    Produces activity metrics used by customer health and churn models.
*/

with events as (

    select * from {{ ref('stg_events') }}

),

aggregated as (

    select
        customer_id,
        event_month,

        count(*)                                                        as total_events,

        count(case when event_type = 'login'           then 1 end)     as login_count,
        count(case when event_type = 'feature_used'    then 1 end)     as feature_usage_count,
        count(case when event_type = 'support_ticket'  then 1 end)     as support_ticket_count,
        count(case when event_type = 'api_call'        then 1 end)     as api_call_count,

        -- boolean flag for any payment failure events that month
        max(case when event_type = 'payment_failed' then 1 else 0 end) as has_payment_failure,

        max(event_date)                                                 as last_event_date

    from events

    group by 1, 2

)

select * from aggregated
