import duckdb
import os

# Dynamically find the directory this script is running in
BASE_DIR = os.path.dirname(os.path.abspath(__file__))
DB_PATH = os.path.join(BASE_DIR, 'dev.duckdb')

# Connect using the absolute path
con = duckdb.connect(DB_PATH)

tables_to_export = [
    'raw_invoices', 
    'raw_closing_file', 
    'fct_monthly_closing_file'  # Kept as original name
]

for table in tables_to_export:
    df = con.execute(f"SELECT * FROM {table} ORDER BY customer_id").fetchdf()
    filename = f"{table}.csv"
    df.to_csv(filename, index=False)
    print(f"Exported {len(df)} rows to {filename}")

con.close()