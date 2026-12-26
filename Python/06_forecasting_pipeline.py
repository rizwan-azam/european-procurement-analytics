# 1. Import required libraries
import pandas as pd
import numpy as np
import pyodbc
import logging
import subprocess
import sys
from pathlib import Path
from statsmodels.tsa.arima.model import ARIMA
from sklearn.metrics import mean_absolute_error, mean_squared_error


# 2. Configure forecasting parameters
FORECAST_DAYS = 7
TRAIN_RATIO = 0.8
CURRENCIES = {"AUD", "CAD", "CHF", "GBP", "JPY", "SEK", "USD"}


# 3. Configure pipeline logging
log_path = Path(__file__).resolve().parent.parent / "Logs"
log_path.mkdir(exist_ok=True)

logging.basicConfig(
    filename=log_path / "forecasting_pipeline.log",
    level=logging.INFO,
    format="%(asctime)s - %(levelname)s - %(message)s"
)


# 4. Establish database connection
def connect_db():
    return pyodbc.connect(
        r"DRIVER={ODBC Driver 17 for SQL Server};"
        r"SERVER=DESKTOP-EQ55Q8H\MSSQLSERVER01;"
        r"DATABASE=EuropeanProcurementDB;"
        r"Trusted_Connection=yes;"
    )


# 5. Display and store pipeline messages
def log_message(message):
    print(message)
    logging.info(message)


# 6. Extract and prepare historical exchange rates
def extract_history(conn):
    cursor = conn.cursor()

    cursor.execute("""
        SELECT d.full_date, c.currency_code, f.exchange_rate
        FROM gold.fact_exchange_rates f
        JOIN gold.dim_date d
            ON f.date_key = d.date_key
        JOIN gold.dim_currency c
            ON f.quote_currency_key = c.currency_key
        WHERE f.base_currency_key = (
            SELECT currency_key
            FROM gold.dim_currency
            WHERE currency_code = 'EUR'
        )
        ORDER BY d.full_date, c.currency_code
    """)

    df = pd.DataFrame(
        [tuple(row) for row in cursor.fetchall()],
        columns=["date", "currency", "exchange_rate"]
    )

    df["date"] = pd.to_datetime(df["date"])
    df["exchange_rate"] = df["exchange_rate"].astype(float)

    # Keep weekday observations
    df = df[df["date"].dt.dayofweek < 5]

    history = df.pivot(
        index="date",
        columns="currency",
        values="exchange_rate"
    ).sort_index()

    # Validate forecasting input
    expected_dates = pd.bdate_range(
        history.index.min(), history.index.max()
    )

    if not history.index.equals(expected_dates):
        raise ValueError("Missing historical weekday dates")

    if set(history.columns) != CURRENCIES:
        raise ValueError("Missing or unexpected currencies")

    if history.isnull().any().any():
        raise ValueError("Missing exchange rates")

    return history


# 7. Check whether forecasts already exist
def forecasts_exist(conn, last_date):
    date_key = int(last_date.strftime("%Y%m%d"))
    cursor = conn.cursor()

    cursor.execute("""
        SELECT COUNT(*)
        FROM gold.fact_exchange_rate_forecasts
        WHERE as_of_date_key = ?
    """, date_key)

    return cursor.fetchone()[0] == len(CURRENCIES) * FORECAST_DAYS


# 8. Train ARIMA with optimizer fallback
def train_arima(history, order=(1, 1, 1)):
    model = ARIMA(history.asfreq("B"), order=order)
    fitted_model = model.fit(method_kwargs={"maxiter": 500})

    # Retry using Powell if convergence fails
    if not fitted_model.mle_retvals["converged"]:
        logging.warning("Retrying ARIMA using Powell optimizer")

        fitted_model = model.fit(
            method_kwargs={"method": "powell", "maxiter": 500}
        )

    if not fitted_model.mle_retvals["converged"]:
        raise RuntimeError("ARIMA convergence failed")

    return fitted_model


# 9. Generate Naive predictions
def naive_forecast(history, steps=FORECAST_DAYS):
    return np.repeat(history.iloc[-1], steps)


# 10. Calculate model performance metrics
def evaluate_model(actual, predicted):
    mae = mean_absolute_error(actual, predicted)
    rmse = np.sqrt(mean_squared_error(actual, predicted))

    return mae, rmse


# 11. Perform expanding-window backtesting
def walk_forward(train_data, test_data, steps=FORECAST_DAYS):
    history = train_data.copy()
    naive_results = []
    arima_results = []

    for i in range(0, len(test_data), steps):
        actual_window = test_data.iloc[i:i + steps]

        # Generate predictions for the current window
        naive_results.extend(
            naive_forecast(history, len(actual_window))
        )

        model = train_arima(history)

        arima_results.extend(
            model.forecast(steps=len(actual_window))
        )

        # Expand history using observed rates
        history = pd.concat([history, actual_window])

    return naive_results, arima_results


# 12. Evaluate and select the best model per currency
def select_models(history):
    split_index = int(len(history) * TRAIN_RATIO)

    train = history.iloc[:split_index]
    test = history.iloc[split_index:]

    results = []

    for currency in history.columns:
        log_message(f"Evaluating currency: {currency}")

        naive_pred, arima_pred = walk_forward(
            train[currency], test[currency]
        )

        naive_mae, naive_rmse = evaluate_model(
            test[currency], naive_pred
        )

        arima_mae, arima_rmse = evaluate_model(
            test[currency], arima_pred
        )

        results.append([
            currency, "Naive", naive_mae, naive_rmse
        ])

        results.append([
            currency, "ARIMA", arima_mae, arima_rmse
        ])

    evaluation = pd.DataFrame(
        results,
        columns=["Currency", "Model", "MAE", "RMSE"]
    )

    # Select models using the lowest MAE
    best_models = evaluation.loc[
        evaluation.groupby("Currency")["MAE"].idxmin()
    ].reset_index(drop=True)

    log_message(best_models.to_string(index=False))

    return best_models


# 13. Generate future exchange rate forecasts
def generate_forecasts(history, best_models):
    last_date = history.index.max()

    future_dates = pd.bdate_range(
        start=last_date + pd.Timedelta(days=1),
        periods=FORECAST_DAYS
    )

    results = []

    for row in best_models.itertuples(index=False):
        series = history[row.Currency]

        # Train the selected model using complete history
        if row.Model == "ARIMA":
            model = train_arima(series)
            predictions = model.forecast(steps=FORECAST_DAYS)
        else:
            predictions = naive_forecast(series)

        # Combine forecast dates and predicted rates
        for date, rate in zip(future_dates, predictions):
            results.append([
                last_date, date, row.Currency, row.Model, rate
            ])

    return pd.DataFrame(
        results,
        columns=[
            "as_of_date", "forecast_date", "currency",
            "model", "predicted_rate"
        ]
    )


# 14. Validate generated forecasts
def validate_forecasts(df):
    if len(df) != len(CURRENCIES) * FORECAST_DAYS:
        raise ValueError("Incomplete forecasts")

    if df.isnull().any().any():
        raise ValueError("Missing forecast values")

    if not np.isfinite(df["predicted_rate"]).all():
        raise ValueError("Non-finite predicted rates")

    if not (df["predicted_rate"] > 0).all():
        raise ValueError("Invalid predicted rates")

    if df.duplicated(
        ["as_of_date", "forecast_date", "currency"]
    ).any():
        raise ValueError("Duplicate forecasts")

    log_message("Forecast validation successful")


# 15. Extend the date dimension for future dates
def update_date_dimension(cursor, forecast_df):
    dates = pd.concat([
        forecast_df["as_of_date"],
        forecast_df["forecast_date"]
    ]).unique()

    for value in dates:
        date = pd.Timestamp(value)

        cursor.execute("""
            INSERT INTO gold.dim_date
            (date_key, full_date, [year], [quarter], [month],
             month_name, [day], day_name, is_weekend)

            SELECT ?, ?, ?, ?, ?, ?, ?, ?, ?
            WHERE NOT EXISTS (
                SELECT 1
                FROM gold.dim_date
                WHERE date_key = ?
            )
        """,
            int(date.strftime("%Y%m%d")),
            date.date(),
            date.year,
            date.quarter,
            date.month,
            date.month_name(),
            date.day,
            date.day_name(),
            int(date.dayofweek >= 5),
            int(date.strftime("%Y%m%d"))
        )


# 16. Load forecasts into the Gold layer
def load_forecasts(conn, forecast_df):
    cursor = conn.cursor()

    # Ensure forecast dates exist in the date dimension
    update_date_dimension(cursor, forecast_df)

    # Map currency codes to surrogate keys
    cursor.execute("""
        SELECT currency_code, currency_key
        FROM gold.dim_currency
    """)

    currency_map = {
        row[0]: row[1] for row in cursor.fetchall()
    }

    for row in forecast_df.itertuples(index=False):
        as_of_key = int(row.as_of_date.strftime("%Y%m%d"))
        forecast_key = int(row.forecast_date.strftime("%Y%m%d"))
        currency_key = currency_map[row.currency]

        # Insert new records without creating duplicates
        cursor.execute("""
            INSERT INTO gold.fact_exchange_rate_forecasts
            (as_of_date_key, forecast_date_key, currency_key,
             model_name, predicted_rate)

            SELECT ?, ?, ?, ?, ?
            WHERE NOT EXISTS (
                SELECT 1
                FROM gold.fact_exchange_rate_forecasts
                WHERE as_of_date_key = ?
                AND forecast_date_key = ?
                AND currency_key = ?
            )
        """,
            as_of_key, forecast_key, currency_key,
            row.model, float(row.predicted_rate),
            as_of_key, forecast_key, currency_key
        )


# 17. Execute the complete forecasting pipeline
def run_forecasting():
    conn = None

    try:
        log_message("Forecasting pipeline started")

        conn = connect_db()
        log_message("Database connected")

        history = extract_history(conn)
        last_date = history.index.max()

        log_message(f"Latest historical date: {last_date.date()}")
        log_message(f"Historical records per currency: {len(history)}")

        # Avoid repeated forecasting for the same date
        if forecasts_exist(conn, last_date):
            log_message("Forecasts already available. No new processing required.")
            return

        best_models = select_models(history)

        forecast_df = generate_forecasts(history, best_models)

        validate_forecasts(forecast_df)

        load_forecasts(conn, forecast_df)

        # Commit date dimension and forecast records together
        conn.commit()

        log_message(f"Total generated forecasts: {len(forecast_df)}")
        log_message("Forecasting pipeline completed successfully")

    except Exception as error:
        if conn is not None:
            conn.rollback()

        logging.exception("Forecasting pipeline failed")
        print("Forecasting failed:", error)
        raise

    finally:
        if conn is not None:
            conn.close()


# 18. Start forecasting pipeline
if __name__ == "__main__":
    run_forecasting()