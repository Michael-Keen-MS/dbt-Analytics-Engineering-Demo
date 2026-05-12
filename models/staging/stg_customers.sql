{{
    config(
        materialized='view'
    )
}}

with source as (

    select * from {{ source('raw', 'customers') }}

),

renamed as (

    select
        customer_id,
        company_name,
        industry,
        employee_count_tier,
        cast(signup_date as date)       as signup_date,
        csm_owner,
        region,

        -- derived columns
        date_diff('day', cast(signup_date as date), current_date)
                                        as customer_age_days,

        current_timestamp               as _loaded_at

    from source

)

select * from renamed
