WITH source AS (
    SELECT * FROM {{ source('raw', 'raw_invoices') }}
),
staged AS (
    SELECT 
        CAST(customer_id AS INTEGER) AS customer_id,
        customer_name,
        currency,
        billing_details,
        CAST(subscription_start_date AS DATE) AS subscription_start_date,
        CAST(subscription_end_date AS DATE) AS subscription_end_date
    FROM source
)
SELECT * FROM staged
