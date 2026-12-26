-- Select project database
USE EuropeanProcurementDB;
GO

-- Create bronze supplier table
IF OBJECT_ID('bronze.suppliers', 'U') IS NULL
BEGIN
    CREATE TABLE bronze.suppliers (
        supplier_id NVARCHAR(50),
        supplier_name NVARCHAR(255),
        country NVARCHAR(100),
        city NVARCHAR(100),
        currency NVARCHAR(20),
        payment_terms_days NVARCHAR(50),
        lead_time_days NVARCHAR(50),
        status NVARCHAR(50),
        email NVARCHAR(255),
        on_time_delivery_pct NVARCHAR(50),
        onboard_date NVARCHAR(50)
    );
END;
GO

-- Verify bronze supplier table
SELECT * FROM bronze.suppliers;
GO

-- Create bronze product table
IF OBJECT_ID('bronze.products', 'U') IS NULL
BEGIN
    CREATE TABLE bronze.products (
        product_id NVARCHAR(50),
        product_name NVARCHAR(255),
        category NVARCHAR(100),
        unit_of_measure NVARCHAR(50),
        monthly_demand NVARCHAR(50),
        target_unit_price_eur NVARCHAR(50),
        status NVARCHAR(50),
        criticality NVARCHAR(50)
    );
END;
GO

-- Verify product table
SELECT * FROM bronze.products;
GO

-- Create bronze quotations table
IF OBJECT_ID('bronze.quotations', 'U') IS NULL
BEGIN
    CREATE TABLE bronze.quotations (
        quotation_id NVARCHAR(50),
        product_id NVARCHAR(50),
        supplier_id NVARCHAR(50),
        quote_date NVARCHAR(50),
        valid_until NVARCHAR(50),
        currency NVARCHAR(20),
        unit_price NVARCHAR(50),
        quoted_quantity NVARCHAR(50),
        minimum_order_quantity NVARCHAR(50),
        discount_pct NVARCHAR(50),
        freight_total NVARCHAR(50),
        lead_time_days NVARCHAR(50),
        incoterm NVARCHAR(50),
        status NVARCHAR(50)
    );
END;
GO

-- Verify quotations table
SELECT * FROM bronze.quotations;
GO

-- Create bronze exchange rates table
IF OBJECT_ID('bronze.exchange_rates', 'U') IS NULL
BEGIN
    CREATE TABLE bronze.exchange_rates (
        [date] NVARCHAR(50),
        base NVARCHAR(20),
        quote NVARCHAR(20),
        rate NVARCHAR(50)
    );
END;
GO

-- Verify exchange rates table
SELECT * FROM bronze.exchange_rates;
GO

-- List all bronze tables
SELECT TABLE_SCHEMA, TABLE_NAME
FROM INFORMATION_SCHEMA.TABLES
WHERE TABLE_SCHEMA = 'bronze'
  AND TABLE_TYPE = 'BASE TABLE';
GO

-- Verify bronze record counts
SELECT 'Suppliers' AS table_name, COUNT(*) AS total_records
FROM bronze.suppliers

UNION ALL

SELECT 'Products', COUNT(*)
FROM bronze.products

UNION ALL

SELECT 'Quotations', COUNT(*)
FROM bronze.quotations

UNION ALL

SELECT 'Exchange Rates', COUNT(*)
FROM bronze.exchange_rates;
GO