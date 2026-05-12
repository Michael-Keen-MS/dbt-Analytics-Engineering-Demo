{{
    config(
        materialized='table'
    )
}}

/*
    Monthly MRR movement table.

    For each calendar month, calculates:
      - new_mrr         MRR from brand-new customers starting that month
      - expansion_mrr   MRR gained from upgrades that took effect that month
      - contraction_mrr MRR lost from downgrades that took effect that month
      - churned_mrr     MRR lost from subscriptions that ended that month
      - net_new_mrr     expansion + new - contraction - churned
      - total_mrr       running total of all active MRR at month-end
*/

with spine as (

    -- generate one row per calendar month from 2022-01 through today
    select
        cast(date_trunc('month', range_date) as date) as month_date
    from (
        select unnest(
            generate_series(
                cast('2022-01-01' as timestamp),
                date_trunc('month', cast(current_date as timestamp)),
                interval '1 month'
            )
        ) as range_date
    )

),

subs as (

    select * from {{ ref('int_subscription_periods') }}

),

-- MRR active at end of each month
monthly_active as (

    select
        s.month_date,
        sp.subscription_id,
        sp.customer_id,
        sp.mrr,
        sp.status,
        sp.subscription_start_date,
        sp.subscription_end_date

    from spine s
    inner join subs sp
        on  sp.subscription_start_date <= s.month_date
        and (sp.subscription_end_date is null
             or sp.subscription_end_date > s.month_date)

),

total_mrr_by_month as (

    select
        month_date,
        sum(mrr) as total_mrr,
        count(distinct customer_id) as active_customers

    from monthly_active
    group by 1

),

new_mrr as (

    -- first subscription start month per customer counts as new
    select
        date_trunc('month', subscription_start_date) as month_date,
        sum(mrr) as new_mrr
    from subs
    where status = 'active'
      and subscription_start_date = (
          select min(s2.subscription_start_date)
          from subs s2
          where s2.customer_id = subs.customer_id
      )
    group by 1

),

expansion_mrr as (

    select
        date_trunc('month', subscription_start_date) as month_date,
        sum(mrr) as expansion_mrr
    from subs
    where status = 'active'
      and subscription_start_date != (
          select min(s2.subscription_start_date)
          from subs s2
          where s2.customer_id = subs.customer_id
      )
      -- only count if this plan costs more than the prior plan
      and mrr > coalesce((
          select s3.mrr
          from subs s3
          where s3.customer_id = subs.customer_id
            and s3.subscription_end_date = subs.subscription_start_date
          limit 1
      ), 0)
    group by 1

),

contraction_mrr as (

    select
        date_trunc('month', subscription_start_date) as month_date,
        sum(mrr) as contraction_mrr
    from subs
    where status = 'active'
      and subscription_start_date != (
          select min(s2.subscription_start_date)
          from subs s2
          where s2.customer_id = subs.customer_id
      )
      -- plan costs less than prior plan
      and mrr < coalesce((
          select s3.mrr
          from subs s3
          where s3.customer_id = subs.customer_id
            and s3.subscription_end_date = subs.subscription_start_date
          limit 1
      ), 9999)
    group by 1

),

churned_mrr as (

    select
        date_trunc('month', subscription_end_date) as month_date,
        sum(mrr) as churned_mrr
    from subs
    where status = 'churned'
      and subscription_end_date is not null
    group by 1

),

final as (

    select
        t.month_date,
        t.active_customers,
        t.total_mrr,
        coalesce(n.new_mrr, 0)          as new_mrr,
        coalesce(e.expansion_mrr, 0)    as expansion_mrr,
        coalesce(c.contraction_mrr, 0)  as contraction_mrr,
        coalesce(ch.churned_mrr, 0)     as churned_mrr,
        coalesce(n.new_mrr, 0)
            + coalesce(e.expansion_mrr, 0)
            - coalesce(c.contraction_mrr, 0)
            - coalesce(ch.churned_mrr, 0)   as net_new_mrr

    from total_mrr_by_month t
    left join new_mrr n         on t.month_date = n.month_date
    left join expansion_mrr e   on t.month_date = e.month_date
    left join contraction_mrr c on t.month_date = c.month_date
    left join churned_mrr ch    on t.month_date = ch.month_date

    order by 1

)

select * from final
