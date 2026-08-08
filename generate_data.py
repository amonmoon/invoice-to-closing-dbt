import pandas as pd
import duckdb
import random
import os
from datetime import datetime, timedelta

# 1. Mock messy billing details
billing_details = [
    "Standard Subscription | 150.00 USD | Promo Discount | -15.00 USD | Sales Tax (8%) | 10.80 USD",
    "Enterprise Tier | 1200.00 USD | Sales Tax (8%) | 86.40 USD",
    "API Overage Charges | 85.50 USD | Promo Discount | -5.00 USD | Sales Tax (8%) | 6.12 USD",
    "Late Payment Fee | -25.00 USD | Standard Subscription | 150.00 USD"
]

invoices = []

# Bucket 1: Existing & Billed (Customer IDs 5000 to 5014)
for cid in range(5000, 5015):
    desc = random.choice(billing_details)
    start = datetime(2025, 1, 1) + timedelta(days=random.randint(0, 30))
    end = start + timedelta(days=30)
    invoices.append({
        "customer_id": str(cid),
        "customer_name": f"Corp_{cid}",
        "currency": "USD",
        "billing_details": desc,
        "subscription_start_date": start.strftime('%Y-%m-%d'),
        "subscription_end_date": end.strftime('%Y-%m-%d')
    })

# Bucket 3: New Customers (Customer IDs 7000 to 7005)
for cid in range(7000, 7006):
    desc = random.choice(billing_details)
    start = datetime(2025, 2, 1) + timedelta(days=random.randint(0, 10))
    end = start + timedelta(days=30)
    invoices.append({
        "customer_id": str(cid),
        "customer_name": f"New_Corp_{cid}",
        "currency": "USD",
        "billing_details": desc,
        "subscription_start_date": start.strftime('%Y-%m-%d'),
        "subscription_end_date": end.strftime('%Y-%m-%d')
    })

df_invoices = pd.DataFrame(invoices)

# 2. Mock Master Ledger (All existing customers)
closing_file = []
# Bucket 1: Existing & Billed (5000 to 5014)
for cid in range(5000, 5015):
    closing_file.append({
        "customer_id": str(cid),
        "customer_name": f"Corp_{cid}",
        "account_status": "Active",
        "subscription_start_date": "2024-12-01",
        "subscription_end_date": "2024-12-31",
        "total_base_charge": 150.00,
        "total_discount": 0.00,
        "total_sales_tax": 12.00,
        "total_net_revenue": 162.00
    })
# Bucket 2: Existing & NOT Billed (5015 to 5025) - Randomizing statuses for dbt tests
for cid in range(5015, 5026):
    closing_file.append({
        "customer_id": str(cid),
        "customer_name": f"Dormant_Corp_{cid}",
        "account_status": random.choice(['Active', 'deactivate', 'terminated']),
        "subscription_start_date": "2024-11-01",
        "subscription_end_date": "2024-11-30",
        "total_base_charge": 150.00,
        "total_discount": 0.00,
        "total_sales_tax": 12.00,
        "total_net_revenue": 162.00
    })

df_closing = pd.DataFrame(closing_file)

# 3. Load into DuckDB (Dynamically finding the directory)
# This makes the script runnable by anyone, on any machine, from the project root.
BASE_DIR = os.path.dirname(os.path.abspath(__file__))
DB_PATH = os.path.join(BASE_DIR, 'dev.duckdb')

con = duckdb.connect(DB_PATH)
con.execute("DROP TABLE IF EXISTS raw_invoices")
con.execute("CREATE TABLE raw_invoices AS SELECT * FROM df_invoices")
con.execute("DROP TABLE IF EXISTS raw_closing_file")
con.execute("CREATE TABLE raw_closing_file AS SELECT * FROM df_closing")
con.close()
print("Mock SaaS data loaded with dates: 15 existing billed, 11 dormant, 6 brand new.")