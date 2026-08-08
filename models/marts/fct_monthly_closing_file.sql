WITH invoices AS (
    SELECT * FROM {{ ref('int_parsed_invoice_lines') }}
),
aggregated_invoices AS (
    SELECT 
        customer_id,
        MAX(customer_name) AS customer_name,
        MIN(subscription_start_date) AS current_start_date,
        MAX(subscription_end_date) AS current_end_date,
        SUM(base_charge) AS total_base_charge,
        SUM(late_charge) AS total_late_charge,
        SUM(discount_amount) AS total_discount,
        SUM(sales_tax_amount) AS total_sales_tax,
        SUM(net_total) AS total_net_revenue
    FROM invoices
    GROUP BY customer_id
),
existing_customers AS (
    SELECT 
        CAST(customer_id AS INTEGER) AS customer_id,
        customer_name,
        account_status,
        CAST(subscription_start_date AS DATE) AS subscription_start_date,
        CAST(subscription_end_date AS DATE) AS subscription_end_date
    FROM {{ source('raw', 'raw_closing_file') }}
)
SELECT
    COALESCE(ec.customer_id, ai.customer_id) AS customer_id,
    COALESCE(ec.customer_name, ai.customer_name) AS customer_name,
    COALESCE(ec.account_status, 'Active') AS account_status,
    COALESCE(ai.current_start_date, ec.subscription_start_date) AS subscription_start_date,
    COALESCE(ai.current_end_date, ec.subscription_end_date) AS subscription_end_date,
    CAST(ROUND(COALESCE(ai.total_base_charge,0),2) AS DECIMAL(12,2)) AS total_base_charge,
    CAST(ROUND(COALESCE(ai.total_late_charge,0),2) AS DECIMAL(12,2)) AS total_late_charge,
    CAST(ROUND(COALESCE(ai.total_discount,0),2) AS DECIMAL(12,2)) AS total_discount,
    CAST(ROUND(COALESCE(ai.total_sales_tax,0),2) AS DECIMAL(12,2)) AS total_sales_tax,
    CAST(ROUND(COALESCE(ai.total_net_revenue,0),2) AS DECIMAL(12,2)) AS total_net_revenue
FROM existing_customers ec
FULL OUTER JOIN aggregated_invoices ai
    ON ec.customer_id = ai.customer_id