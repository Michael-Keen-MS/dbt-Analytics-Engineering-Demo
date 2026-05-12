{{
    config(
        materialized='table'
    )
}}

/*
    Monthly cohort retention table.

    For each signup cohort (month of first subscription), tracks how many
    customers retained at 0, 1, 2, ... 12 months out.

    A customer is "retained" in month N if they had at least one active
    subscription at month N after their cohort month.
*/

with subs as (

    select * from {{ ref('int_subscription_periods') }}

),

-- cohort = the month of a customer's first-ever subscription
customer_cohorts as (

    select
        customer_id,
        date_trunc('month', min(subscription_start_date)) as cohort_month

    from subs
    group by 1

),

-- cohort size (customers who started in each month)
cohort_sizes as (

    select
        cohort_month,
        count(distinct customer_id) as cohort_size

    from customer_cohorts
    group by 1

),

-- for each customer, generate which months they were active
-- by checking if they had a subscription covering that month
month_spine as (

    select unnest(generate_series(0, 12)) as months_out

),

cohort_activity as (

    select
        cc.customer_id,
        cc.cohort_month,
        ms.months_out,
        date_add(cc.cohort_month, interval (ms.months_out || ' months')::interval)
                                        as activity_month

    from customer_cohorts cc
    cross join month_spine ms

),

-- check if customer had an active subscription in each activity_month
retained as (

    select
        ca.customer_id,
        ca.cohort_month,
        ca.months_out,
        ca.activity_month,

        -- retained if any subscription was active during that month
        max(case
            when s.subscription_start_date <= ca.activity_month
             and (s.subscription_end_date is null
                  or s.subscription_end_date > ca.activity_month)
            then 1
            else 0
        end)                            as is_retained

    from cohort_activity ca
    left join subs s
        on  ca.customer_id = s.customer_id

    -- only look at months up to the current month (future not yet earned)
    where ca.activity_month <= date_trunc('month', current_date)

    group by 1, 2, 3, 4

),

aggregated as (

    select
        r.cohort_month,
        r.months_out,
        cs.cohort_size                              as customers_in_cohort,
        sum(r.is_retained)                          as customers_retained,
        round(
            100.0 * sum(r.is_retained) / cs.cohort_size,
            2
        )                                           as retention_rate

    from retained r
    inner join cohort_sizes cs
        on r.cohort_month = cs.cohort_month

    group by 1, 2, cs.cohort_size
    having cs.cohort_size >= 3   -- filter out tiny cohorts

)

select
    cohort_month,
    months_out,
    customers_in_cohort,
    customers_retained,
    retention_rate

from aggregated
order by cohort_month, months_out
