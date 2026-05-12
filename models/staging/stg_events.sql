{{
    config(
        materialized='view'
    )
}}

with source as (

    select * from {{ source('raw', 'events') }}

),

renamed as (

    select
        event_id,
        customer_id,
        cast(event_date as date)                        as event_date,
        event_type,
        event_detail,

        -- derived columns
        date_trunc('month', cast(event_date as date))   as event_month,

        current_timestamp                               as _loaded_at

    from source

)

select * from renamed
