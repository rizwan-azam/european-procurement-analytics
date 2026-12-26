# European Procurement & Currency Risk Analytics

**Project ID:** DE-001  
**Version:** 1.0  
**Author:** Rizwan Azam

## Project Overview

An end-to-end data engineering and analytics project designed
to help European businesses compare international suppliers,
monitor currency risk and identify potential procurement savings.

## Business Objectives

- Compare supplier quotations in EUR.
- Identify cost-effective suppliers.
- Analyze exchange rate impact on purchasing costs.
- Identify potential cost savings.
- Forecast exchange rates for the next seven weekdays.

## Technology Stack

- Microsoft Excel
- Python and Jupyter Notebook
- SQL Server and SSMS
- Power BI and DAX
- REST API (Frankfurter)
- Windows Task Scheduler
- Git and GitHub

## Data Architecture

Excel + REST API → Python ETL → SQL Server
(Bronze → Silver → Gold) → Power BI

Gold Layer → Python Forecasting → SQL Server

## Implemented Features

- Data collection through REST API
- Data profiling, cleaning and validation
- Master data management
- Data quarantine and quality flags
- Medallion architecture
- Star schema and surrogate keys
- Incremental data loading
- Automated ETL and forecasting pipelines
- Logging and transaction management
- ARIMA and Naive forecasting models
- Interactive Power BI dashboard

## Dashboard

![Procurement Dashboard](Screenshots/dashboard_v1.png)

## Project Results

- 20 products
- 11 suppliers
- 58 analytical quotations
- 5,166 exchange rate records at the last recorded test
- 7 foreign currencies
- 49 forecasts per forecasting cycle

## Project Structure

- Data: Raw and cleaned datasets
- Python: Notebooks and automated pipelines
- SQL: Database setup and warehouse modeling
- Power BI: Dashboard
- Documentation: Project records
- Screenshots: Dashboard preview

## Automation

Windows Task Scheduler orchestrates daily exchange rate
collection, incremental database loading and forecasting.

Business data is synthetic and static in Version 1.
Exchange rate data is updated dynamically through the API.

## Future Improvements

- Dynamic historical currency impact analysis
- Predictive procurement dashboard
- Automated business data ingestion
- Cloud deployment

## Data Source

https://frankfurter.dev/

## Project Status

Version 1 — Local implementation completed.
Further enhancements are planned for Version 2.