{{
    config(
        materialized='view'
    )
}}

with source as (

    select * from {{ source('raw', 'subscriptions') }}

),

renamed as (

    select
        subscription_id,
        customer_id,
        plan_tier,
        mrr,
        start_date,
        end_date,
        status,
        payment_status,

        -- derived columns
        case
            when status = 'active' then true
            else false
        end                                             as is_active,

        case
            when end_date is not null
                then date_diff('day', start_date, end_date)
            else null
        end                                             as subscription_length_days,

        mrr * 12                                        as annual_contract_value,

        current_timestamp                               as _loaded_at

    from source

)

select * from renamed
