
# 1. Import required libraries
import requests
import pandas as pd
import pyodbc
import logging
from pathlib import Path


# 2. Configure pipeline settings
CURRENCIES = {"USD", "GBP", "CHF", "JPY", "CAD", "AUD", "SEK"}
API_URL = "https://api.frankfurter.dev/v2/rates"

log_path = Path(__file__).resolve().parent.parent / "Logs"
log_path.mkdir(exist_ok=True)

logging.basicConfig(
    filename=log_path / "etl_pipeline.log",
    level=logging.INFO,
    format="%(asctime)s - %(levelname)s - %(message)s"
)


# 3. Connect to SQL Server
def connect_db():
    return pyodbc.connect(
        r"DRIVER={ODBC Driver 17 for SQL Server};"
        r"SERVER=DESKTOP-EQ55Q8H\MSSQLSERVER01;"
        r"DATABASE=EuropeanProcurementDB;"
        r"Trusted_Connection=yes;"
    )


# 4. Display and log pipeline messages
def log_message(message):
    print(message)
    logging.info(message)


# 5. Get the latest loaded date
def get_last_date(cursor):
    cursor.execute("SELECT MAX([date]) FROM silver.exchange_rates")
    return cursor.fetchone()[0]


# 6. Extract new exchange rates from API
def extract_rates(last_date):
    start_date = pd.Timestamp(last_date) + pd.Timedelta(days=1)
    end_date = pd.Timestamp.today().normalize()

    # Skip extraction if data is up to date
    if start_date > end_date:
        return pd.DataFrame()

    params = {
        "base": "EUR",
        "quotes": ",".join(sorted(CURRENCIES)),
        "from": start_date.strftime("%Y-%m-%d"),
        "to": end_date.strftime("%Y-%m-%d")
    }

    response = requests.get(API_URL, params=params, timeout=30)
    response.raise_for_status()

    return pd.DataFrame(response.json())


# 7. Validate extracted exchange rates
def validate_rates(df):
    if df.isnull().any().any():
        raise ValueError("Missing values")

    if df.duplicated(["date", "base", "quote"]).any():
        raise ValueError("Duplicate records")

    if not (df["rate"] > 0).all():
        raise ValueError("Invalid exchange rates")

    if not (df["base"] == "EUR").all():
        raise ValueError("Invalid base currency")

    # Check all required currencies for each date
    for date, group in df.groupby("date"):
        if set(group["quote"]) != CURRENCIES:
            raise ValueError(f"Incomplete currencies: {date}")

    if (pd.to_datetime(df["date"]) > pd.Timestamp.today().normalize()).any():
        raise ValueError("Future dates")

    log_message("Validation successful")


# 8. Display table record count
def show_count(cursor, table):
    cursor.execute(f"SELECT COUNT(*) FROM {table}")
    log_message(f"{table}: {cursor.fetchone()[0]} records")


# 9. Reusable Bronze and Silver loading function
def load_exchange_rates(cursor, layer, df):
    if layer not in ("bronze", "silver"):
        raise ValueError("Invalid layer")

    table = f"{layer}.exchange_rates"

    # Insert only new records
    for row in df.itertuples(index=False):
        cursor.execute(f"""
            INSERT INTO {table} ([date], base, quote, rate)
            SELECT ?, ?, ?, ?
            WHERE NOT EXISTS (
                SELECT 1 FROM {table}
                WHERE [date] = ? AND base = ? AND quote = ?
            )
        """, row.date, row.base, row.quote, str(row.rate),
             row.date, row.base, row.quote)

    show_count(cursor, table)


# 10. Extend the Gold date dimension
def update_date_dimension(cursor):
    cursor.execute("""
        INSERT INTO gold.dim_date (
            date_key, full_date, [year], [quarter],
            [month], month_name, [day], day_name, is_weekend
        )
        SELECT DISTINCT
            CONVERT(INT, CONVERT(CHAR(8), e.[date], 112)),
            e.[date],
            YEAR(e.[date]),
            DATEPART(QUARTER, e.[date]),
            MONTH(e.[date]),
            DATENAME(MONTH, e.[date]),
            DAY(e.[date]),
            DATENAME(WEEKDAY, e.[date]),
            CASE
                WHEN DATEDIFF(DAY, '19000101', e.[date]) % 7 IN (5, 6)
                THEN 1 ELSE 0
            END
        FROM silver.exchange_rates e
        WHERE NOT EXISTS (
            SELECT 1 FROM gold.dim_date d
            WHERE d.full_date = e.[date]
        )
    """)


# 11. Load exchange rates into Gold fact table
def load_gold(cursor):
    update_date_dimension(cursor)

    # Map dimension keys and insert new facts
    cursor.execute("""
        INSERT INTO gold.fact_exchange_rates (
            date_key, base_currency_key,
            quote_currency_key, exchange_rate
        )
        SELECT
            d.date_key,
            b.currency_key,
            q.currency_key,
            e.rate
        FROM silver.exchange_rates e
        JOIN gold.dim_date d
            ON e.[date] = d.full_date
        JOIN gold.dim_currency b
            ON e.base = b.currency_code
        JOIN gold.dim_currency q
            ON e.quote = q.currency_code
        WHERE NOT EXISTS (
            SELECT 1 FROM gold.fact_exchange_rates f
            WHERE f.date_key = d.date_key
              AND f.base_currency_key = b.currency_key
              AND f.quote_currency_key = q.currency_key
        )
    """)

    show_count(cursor, "gold.fact_exchange_rates")


# 12. Execute the complete ETL pipeline
def run_pipeline():
    conn = None

    try:
        log_message("ETL pipeline started")

        conn = connect_db()
        cursor = conn.cursor()

        log_message("Database connected")

        # Extract new data
        last_date = get_last_date(cursor)
        log_message(f"Last loaded date: {last_date}")

        df = extract_rates(last_date)
        log_message(f"Retrieved records: {len(df)}")

        if df.empty:
            log_message("No new records available")
            return

        # Validate and load all layers
        validate_rates(df)
        load_exchange_rates(cursor, "bronze", df)
        load_exchange_rates(cursor, "silver", df)
        load_gold(cursor)

        # Save all database changes together
        conn.commit()
        log_message("ETL pipeline completed successfully")

    except Exception as error:

        # Undo changes if any step fails
        if conn is not None:
            conn.rollback()

        logging.exception("ETL pipeline failed")
        print("Pipeline failed:", error)
        raise

    finally:

        # Release database connection
        if conn is not None:
            conn.close()


# 13. Execute ETL followed by forecasting
if __name__ == "__main__":
    import subprocess
    import sys

    run_pipeline()

    # Start forecasting after successful ETL
    log_message("Starting forecasting pipeline")

    subprocess.run(
        [sys.executable, str(Path(__file__).with_name(
            "06_forecasting_pipeline.py"
        ))],
        check=True
    )

    log_message("Complete workflow finished successfully")