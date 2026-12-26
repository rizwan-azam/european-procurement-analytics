-- Select project database
USE EuropeanProcurementDB;
GO
-- Create cleaned supplier table
IF OBJECT_ID('silver.suppliers', 'U') IS NULL
BEGIN
    CREATE TABLE silver.suppliers (
        supplier_id NVARCHAR(50) PRIMARY KEY,
        supplier_name NVARCHAR(255) NOT NULL,
        country NVARCHAR(100),
        city NVARCHAR(100),
        currency CHAR(3),
        payment_terms_days INT CHECK (payment_terms_days >= 0),
        lead_time_days INT CHECK (lead_time_days >= 0),
        status NVARCHAR(50),
        email NVARCHAR(255),
        on_time_delivery_pct DECIMAL(5,2)
            CHECK (on_time_delivery_pct BETWEEN 0 AND 100),
        onboard_date DATE,
        requires_review BIT NOT NULL
    );
END;
GO

-- Verify silver supplier table
SELECT * FROM silver.suppliers;
GO

-- Create cleaned product table
IF OBJECT_ID('silver.products', 'U') IS NULL
BEGIN
    CREATE TABLE silver.products (
        product_id NVARCHAR(50) PRIMARY KEY,
        product_name NVARCHAR(255) NOT NULL,
        category NVARCHAR(100),
        unit_of_measure NVARCHAR(50),
        monthly_demand INT NOT NULL
            CHECK (monthly_demand >= 0),
        target_unit_price_eur DECIMAL(18,2) NOT NULL
            CHECK (target_unit_price_eur > 0),
        status NVARCHAR(50),
        criticality NVARCHAR(50),
        requires_review BIT NOT NULL
    );
END;
GO

-- Verify silver product table
SELECT * FROM silver.products;
GO

-- Create cleaned quotations table
IF OBJECT_ID('silver.quotations', 'U') IS NULL
BEGIN
    CREATE TABLE silver.quotations (
        quotation_id NVARCHAR(50) PRIMARY KEY,
        product_id NVARCHAR(50) NOT NULL,
        supplier_id NVARCHAR(50) NOT NULL,
        quote_date DATE NOT NULL,
        valid_until DATE NOT NULL,
        currency CHAR(3) NOT NULL,
        unit_price DECIMAL(18,4) NOT NULL CHECK (unit_price > 0),
        quoted_quantity INT NOT NULL CHECK (quoted_quantity > 0),
        minimum_order_quantity INT CHECK (minimum_order_quantity >= 0),
        discount_pct DECIMAL(5,2) CHECK (discount_pct BETWEEN 0 AND 100),
        freight_total DECIMAL(18,2) NOT NULL CHECK (freight_total >= 0),
        lead_time_days INT CHECK (lead_time_days >= 0),
        incoterm NVARCHAR(50),
        status NVARCHAR(50),
        requires_review BIT NOT NULL,

        -- Define relationships
        FOREIGN KEY (product_id)
            REFERENCES silver.products(product_id),

        FOREIGN KEY (supplier_id)
            REFERENCES silver.suppliers(supplier_id),

        -- Validate quotation period
        CHECK (valid_until >= quote_date)
    );
END;
GO

-- Verify silver quotations table
SELECT * FROM silver.quotations;
GO

-- Create cleaned exchange rates table
IF OBJECT_ID('silver.exchange_rates', 'U') IS NULL
BEGIN
    CREATE TABLE silver.exchange_rates (
        [date] DATE NOT NULL,
        base CHAR(3) NOT NULL,
        quote CHAR(3) NOT NULL,
        rate DECIMAL(18,8) NOT NULL CHECK (rate > 0),

        -- Prevent duplicate exchange rates
        PRIMARY KEY ([date], base, quote)
    );
END;
GO

-- Verify silver exchange rates table
SELECT * FROM silver.exchange_rates;
GO

-- Create quarantine table
IF OBJECT_ID('silver.quotations_quarantined', 'U') IS NULL
BEGIN
    CREATE TABLE silver.quotations_quarantined (
        quarantine_id INT IDENTITY(1,1) PRIMARY KEY,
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
        status NVARCHAR(50),
        requires_review BIT,
        quarantine_reason NVARCHAR(500)
    );
END;
GO

-- Verify quarantine table
SELECT * FROM silver.quotations_quarantined;
GO
-- List all silver tables
SELECT TABLE_SCHEMA, TABLE_NAME
FROM INFORMATION_SCHEMA.TABLES
WHERE TABLE_SCHEMA = 'silver'
  AND TABLE_TYPE = 'BASE TABLE';
GO
-- Verify silver record counts
SELECT 'Suppliers' AS table_name, COUNT(*) AS total_records
FROM silver.suppliers

UNION ALL

SELECT 'Products', COUNT(*)
FROM silver.products

UNION ALL

SELECT 'Quotations', COUNT(*)
FROM silver.quotations

UNION ALL

SELECT 'Exchange Rates', COUNT(*)
FROM silver.exchange_rates

UNION ALL

SELECT 'Quarantined', COUNT(*)
FROM silver.quotations_quarantined;
GO