WITH base AS (
    SELECT *
    FROM {{ ref('stg_invoices') }}
),

parsed AS (
    SELECT
        customer_id,
        customer_name,
        currency,
        billing_details,
        subscription_start_date,
        subscription_end_date,

        TRY_CAST(
            NULLIF(
                REGEXP_EXTRACT(
                    billing_details,
                    '(?:Standard Subscription|Tier|API)[^|]*\|\s*([0-9.]+)\s*USD',
                    1
                ),
                ''
            ) AS DECIMAL(12,2)
        ) AS base_charge,

        TRY_CAST(
            NULLIF(
                REGEXP_EXTRACT(
                    billing_details,
                    '(?i)late[^|]*\|\s*(-?[0-9.]+)\s*USD',
                    1
                ),
                ''
            ) AS DECIMAL(12,2)
        ) AS late_charge,

        TRY_CAST(
            NULLIF(
                REGEXP_EXTRACT(
                    billing_details,
                    '(?i)discount[^|]*\|\s*(-?[0-9.]+)\s*USD',
                    1
                ),
                ''
            ) AS DECIMAL(12,2)
        ) AS discount_amount,

        TRY_CAST(
            NULLIF(
                REGEXP_EXTRACT(
                    billing_details,
                    '(?i)tax[^|]*\|\s*([0-9.]+)\s*USD',
                    1
                ),
                ''
            ) AS DECIMAL(12,2)
        ) AS sales_tax_amount

    FROM base
),

final AS (
    SELECT
        *,
        CAST(
            COALESCE(base_charge, 0)
            + COALESCE(late_charge, 0)
            - ABS(COALESCE(discount_amount, 0))
            + COALESCE(sales_tax_amount, 0)
            AS DECIMAL(12,2)
        ) AS net_total
    FROM parsed
)

SELECT *
FROM final