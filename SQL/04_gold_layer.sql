-- Select project database
USE EuropeanProcurementDB;
GO
-- Create product dimension
IF OBJECT_ID('gold.dim_product', 'U') IS NULL
BEGIN
    CREATE TABLE gold.dim_product (
        product_key INT IDENTITY(1,1) PRIMARY KEY,
        product_id NVARCHAR(50) NOT NULL UNIQUE,
        product_name NVARCHAR(255) NOT NULL,
        category NVARCHAR(100),
        unit_of_measure NVARCHAR(50),
        monthly_demand INT,
        target_unit_price_eur DECIMAL(18,2),
        status NVARCHAR(50),
        criticality NVARCHAR(50),
        requires_review BIT NOT NULL
    );
END;
GO

-- Verify product dimension
SELECT * FROM gold.dim_product;
GO

-- Create supplier dimension
IF OBJECT_ID('gold.dim_supplier', 'U') IS NULL
BEGIN
    CREATE TABLE gold.dim_supplier (
        supplier_key INT IDENTITY(1,1) PRIMARY KEY,
        supplier_id NVARCHAR(50) NOT NULL UNIQUE,
        supplier_name NVARCHAR(255) NOT NULL,
        country NVARCHAR(100),
        city NVARCHAR(100),
        currency CHAR(3),
        payment_terms_days INT,
        lead_time_days INT,
        status NVARCHAR(50),
        email NVARCHAR(255),
        on_time_delivery_pct DECIMAL(5,2),
        onboard_date DATE,
        requires_review BIT NOT NULL
    );
END;
GO

-- Verify supplier dimension
SELECT * FROM gold.dim_supplier;
GO

-- Create currency dimension
IF OBJECT_ID('gold.dim_currency', 'U') IS NULL
BEGIN
    CREATE TABLE gold.dim_currency (
        currency_key INT IDENTITY(1,1) PRIMARY KEY,
        currency_code CHAR(3) NOT NULL UNIQUE,
        currency_name NVARCHAR(100) NOT NULL
    );
END;
GO

-- Verify currency dimension
SELECT * FROM gold.dim_currency;
GO

-- Create date dimension
IF OBJECT_ID('gold.dim_date', 'U') IS NULL
BEGIN
    CREATE TABLE gold.dim_date (
        date_key INT PRIMARY KEY,
        full_date DATE NOT NULL UNIQUE,
        [year] INT NOT NULL,
        [quarter] INT NOT NULL,
        [month] INT NOT NULL,
        month_name NVARCHAR(20),
        [day] INT NOT NULL,
        day_name NVARCHAR(20),
        is_weekend BIT NOT NULL
    );
END;
GO

-- Verify date dimension
SELECT * FROM gold.dim_date;
GO

-- Create quotations fact table
IF OBJECT_ID('gold.fact_quotations', 'U') IS NULL
BEGIN
    CREATE TABLE gold.fact_quotations (
        quotation_key INT IDENTITY(1,1) PRIMARY KEY,
        quotation_id NVARCHAR(50) NOT NULL UNIQUE,

        -- Dimension keys
        product_key INT NOT NULL,
        supplier_key INT NOT NULL,
        currency_key INT NOT NULL,
        date_key INT NOT NULL,

        -- Quotation measures
        unit_price DECIMAL(18,4) NOT NULL,
        quoted_quantity INT NOT NULL,
        minimum_order_quantity INT,
        discount_pct DECIMAL(5,2),
        freight_total DECIMAL(18,2),
        lead_time_days INT,

        -- Calculated financial measures
        exchange_rate DECIMAL(18,8),
        unit_price_eur DECIMAL(18,4),
        total_cost_eur DECIMAL(18,2),
        landed_unit_cost_eur DECIMAL(18,4),

        -- Additional quotation details
        valid_until DATE,
        incoterm NVARCHAR(50),
        status NVARCHAR(50),
        requires_review BIT NOT NULL,

        -- Dimension relationships
        FOREIGN KEY (product_key)
            REFERENCES gold.dim_product(product_key),

        FOREIGN KEY (supplier_key)
            REFERENCES gold.dim_supplier(supplier_key),

        FOREIGN KEY (currency_key)
            REFERENCES gold.dim_currency(currency_key),

        FOREIGN KEY (date_key)
            REFERENCES gold.dim_date(date_key)
    );
END;
GO

-- Verify quotations fact table
SELECT * FROM gold.fact_quotations;
GO

-- Create exchange rates fact table
IF OBJECT_ID('gold.fact_exchange_rates', 'U') IS NULL
BEGIN
    CREATE TABLE gold.fact_exchange_rates (
        date_key INT NOT NULL,
        base_currency_key INT NOT NULL,
        quote_currency_key INT NOT NULL,
        exchange_rate DECIMAL(18,8) NOT NULL
            CHECK (exchange_rate > 0),

        -- Composite primary key
        PRIMARY KEY (
            date_key,
            base_currency_key,
            quote_currency_key
        ),

        -- Dimension relationships
        FOREIGN KEY (date_key)
            REFERENCES gold.dim_date(date_key),

        FOREIGN KEY (base_currency_key)
            REFERENCES gold.dim_currency(currency_key),

        FOREIGN KEY (quote_currency_key)
            REFERENCES gold.dim_currency(currency_key)
    );
END;
GO

-- Verify exchange rates fact table
SELECT * FROM gold.fact_exchange_rates;
GO

-- List all gold tables
SELECT TABLE_SCHEMA, TABLE_NAME
FROM INFORMATION_SCHEMA.TABLES
WHERE TABLE_SCHEMA = 'gold'
  AND TABLE_TYPE = 'BASE TABLE';
GO

-- Load product dimension from silver
INSERT INTO gold.dim_product (
    product_id,
    product_name,
    category,
    unit_of_measure,
    monthly_demand,
    target_unit_price_eur,
    status,
    criticality,
    requires_review
)
SELECT
    p.product_id,
    p.product_name,
    p.category,
    p.unit_of_measure,
    p.monthly_demand,
    p.target_unit_price_eur,
    p.status,
    p.criticality,
    p.requires_review
FROM silver.products p
WHERE NOT EXISTS (
    SELECT 1
    FROM gold.dim_product g
    WHERE g.product_id = p.product_id
);
GO

-- Verify product dimension
SELECT * FROM gold.dim_product;
GO
-- Load supplier dimension from silver
INSERT INTO gold.dim_supplier (
    supplier_id,
    supplier_name,
    country,
    city,
    currency,
    payment_terms_days,
    lead_time_days,
    status,
    email,
    on_time_delivery_pct,
    onboard_date,
    requires_review
)
SELECT
    s.supplier_id,
    s.supplier_name,
    s.country,
    s.city,
    s.currency,
    s.payment_terms_days,
    s.lead_time_days,
    s.status,
    s.email,
    s.on_time_delivery_pct,
    s.onboard_date,
    s.requires_review
FROM silver.suppliers s
WHERE NOT EXISTS (
    SELECT 1
    FROM gold.dim_supplier g
    WHERE g.supplier_id = s.supplier_id
);
GO

-- Verify supplier dimension
SELECT * FROM gold.dim_supplier;
GO

-- Load currency dimension
INSERT INTO gold.dim_currency (
    currency_code,
    currency_name
)
SELECT v.currency_code, v.currency_name
FROM (VALUES
    ('EUR', 'Euro'),
    ('USD', 'US Dollar'),
    ('GBP', 'British Pound'),
    ('CHF', 'Swiss Franc'),
    ('JPY', 'Japanese Yen'),
    ('CAD', 'Canadian Dollar'),
    ('AUD', 'Australian Dollar'),
    ('SEK', 'Swedish Krona')
) AS v(currency_code, currency_name)
WHERE NOT EXISTS (
    SELECT 1
    FROM gold.dim_currency g
    WHERE g.currency_code = v.currency_code
);
GO

-- Verify currency dimension
SELECT * FROM gold.dim_currency;
GO

-- Identify calendar date range
DECLARE @StartDate DATE;
DECLARE @EndDate DATE;

SELECT
    @StartDate = MIN(d),
    @EndDate = MAX(d)
FROM (
    SELECT [date] AS d FROM silver.exchange_rates
    UNION ALL
    SELECT quote_date FROM silver.quotations
    UNION ALL
    SELECT valid_until FROM silver.quotations
) AS dates;

-- Generate continuous calendar
;WITH DateSeries AS (
    SELECT @StartDate AS full_date

    UNION ALL

    SELECT DATEADD(DAY, 1, full_date)
    FROM DateSeries
    WHERE full_date < @EndDate
)

-- Load date dimension
INSERT INTO gold.dim_date (
    date_key, full_date, [year], [quarter],
    [month], month_name, [day], day_name, is_weekend
)
SELECT
    CONVERT(INT, CONVERT(CHAR(8), full_date, 112)),
    full_date,
    YEAR(full_date),
    DATEPART(QUARTER, full_date),
    MONTH(full_date),
    DATENAME(MONTH, full_date),
    DAY(full_date),
    DATENAME(WEEKDAY, full_date),
    CASE
        WHEN DATEDIFF(DAY, '19000101', full_date) % 7 IN (5, 6)
        THEN 1 ELSE 0
    END
FROM DateSeries d
WHERE NOT EXISTS (
    SELECT 1
    FROM gold.dim_date g
    WHERE g.full_date = d.full_date
)
OPTION (MAXRECURSION 0);
GO

-- Verify date dimension
SELECT COUNT(*) AS total_dates,
       MIN(full_date) AS start_date,
       MAX(full_date) AS end_date
FROM gold.dim_date;
GO
-- Load exchange rate fact table
INSERT INTO gold.fact_exchange_rates (
    date_key,
    base_currency_key,
    quote_currency_key,
    exchange_rate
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
    SELECT 1
    FROM gold.fact_exchange_rates f
    WHERE f.date_key = d.date_key
      AND f.base_currency_key = b.currency_key
      AND f.quote_currency_key = q.currency_key
);
GO

-- Verify fact records
SELECT COUNT(*) AS total_records
FROM gold.fact_exchange_rates;
GO

-- Preview fact table
SELECT TOP 10 *
FROM gold.fact_exchange_rates;
GO
-- Identify quotations with missing exchange rates
SELECT
    q.quotation_id,
    q.quote_date,
    q.currency
FROM silver.quotations q

LEFT JOIN silver.exchange_rates e
    ON q.quote_date = e.[date]
    AND q.currency = e.quote
    AND e.base = 'EUR'

WHERE q.currency <> 'EUR'
    AND e.rate IS NULL;
GO
-- Match quotations with daily exchange rates
SELECT
    q.quotation_id,
    q.quote_date,
    q.currency,
    q.unit_price,
    e.rate
FROM silver.quotations q
LEFT JOIN silver.exchange_rates e
    ON q.quote_date = e.[date]
    AND q.currency = e.quote
    AND e.base = 'EUR';
GO

-- Assign conversion rates
SELECT
    q.quotation_id,
    q.currency,
    q.unit_price,
    CASE
        WHEN q.currency = 'EUR' THEN 1
        ELSE e.rate
    END AS exchange_rate
FROM silver.quotations q
LEFT JOIN silver.exchange_rates e
    ON q.quote_date = e.[date]
    AND q.currency = e.quote
    AND e.base = 'EUR';
GO

-- Match products, suppliers and exchange rates
SELECT
    q.quotation_id,
    q.product_id,
    p.product_name,
    s.supplier_name,
    q.quote_date,
    q.currency,
    q.unit_price,
    CASE
        WHEN q.currency = 'EUR' THEN 1
        ELSE e.rate
    END AS exchange_rate
FROM silver.quotations q
JOIN silver.products p
    ON q.product_id = p.product_id
JOIN silver.suppliers s
    ON q.supplier_id = s.supplier_id
LEFT JOIN silver.exchange_rates e
    ON q.quote_date = e.[date]
    AND q.currency = e.quote
    AND e.base = 'EUR'
ORDER BY q.product_id;
GO

-- Prepare exchange rates
WITH QuoteRates AS (
    SELECT q.*,
        CASE
            WHEN q.currency = 'EUR' THEN 1
            ELSE e.rate
        END AS exchange_rate
    FROM silver.quotations q
    LEFT JOIN silver.exchange_rates e
        ON q.quote_date = e.[date]
        AND q.currency = e.quote
        AND e.base = 'EUR'
)

-- Calculate EUR costs
SELECT
    quotation_id,
    product_id,
    supplier_id,
    currency,
    unit_price,
    exchange_rate,
    quoted_quantity,
    discount_pct,
    freight_total,

    ROUND(unit_price / exchange_rate, 4)
        AS unit_price_eur,

    ROUND((unit_price * quoted_quantity *
        (1 - discount_pct / 100.0) + freight_total)
        / exchange_rate, 2)
        AS total_cost_eur,

    ROUND((unit_price * quoted_quantity *
        (1 - discount_pct / 100.0) + freight_total)
        / exchange_rate / quoted_quantity, 4)
        AS landed_unit_cost_eur

FROM QuoteRates
WHERE quotation_id <> 'Q0007'
ORDER BY product_id;
GO
-- Prepare exchange rates
WITH QuoteRates AS (
    SELECT q.*,
        CASE
            WHEN q.currency = 'EUR' THEN 1
            ELSE e.rate
        END AS exchange_rate
    FROM silver.quotations q
    LEFT JOIN silver.exchange_rates e
        ON q.quote_date = e.[date]
        AND q.currency = e.quote
        AND e.base = 'EUR'
)

-- Load quotation facts
INSERT INTO gold.fact_quotations (
    quotation_id, product_key, supplier_key,
    currency_key, date_key, unit_price,
    quoted_quantity, minimum_order_quantity,
    discount_pct, freight_total, lead_time_days,
    exchange_rate, unit_price_eur, total_cost_eur,
    landed_unit_cost_eur, valid_until,
    incoterm, status, requires_review
)
SELECT
    q.quotation_id,
    p.product_key,
    s.supplier_key,
    c.currency_key,
    d.date_key,
    q.unit_price,
    q.quoted_quantity,
    q.minimum_order_quantity,
    q.discount_pct,
    q.freight_total,
    q.lead_time_days,
    q.exchange_rate,

    ROUND(q.unit_price / q.exchange_rate, 4),

    ROUND((q.unit_price * q.quoted_quantity *
        (1 - q.discount_pct / 100.0) + q.freight_total)
        / q.exchange_rate, 2),

    ROUND((q.unit_price * q.quoted_quantity *
        (1 - q.discount_pct / 100.0) + q.freight_total)
        / q.exchange_rate / q.quoted_quantity, 4),

    q.valid_until,
    q.incoterm,
    q.status,
    q.requires_review

FROM QuoteRates q
JOIN gold.dim_product p
    ON q.product_id = p.product_id
JOIN gold.dim_supplier s
    ON q.supplier_id = s.supplier_id
JOIN gold.dim_currency c
    ON q.currency = c.currency_code
JOIN gold.dim_date d
    ON q.quote_date = d.full_date

WHERE q.quotation_id <> 'Q0007'
AND NOT EXISTS (
    SELECT 1
    FROM gold.fact_quotations f
    WHERE f.quotation_id = q.quotation_id
);
GO

-- Verify loaded records
SELECT COUNT(*) AS total_quotations
FROM gold.fact_quotations;
GO

