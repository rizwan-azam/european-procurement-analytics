USE EuropeanProcurementDB;
GO

-- Check Gold record counts
SELECT 'Products' AS table_name, COUNT(*) AS records
FROM gold.dim_product
UNION ALL
SELECT 'Suppliers', COUNT(*) FROM gold.dim_supplier
UNION ALL
SELECT 'Currencies', COUNT(*) FROM gold.dim_currency
UNION ALL
SELECT 'Dates', COUNT(*) FROM gold.dim_date
UNION ALL
SELECT 'Exchange Rates', COUNT(*) FROM gold.fact_exchange_rates
UNION ALL
SELECT 'Quotations', COUNT(*) FROM gold.fact_quotations;
GO

-- Check duplicate quotations
SELECT quotation_id, COUNT(*) AS records
FROM gold.fact_quotations
GROUP BY quotation_id
HAVING COUNT(*) > 1;
GO

-- Check invalid financial values
SELECT *
FROM gold.fact_quotations
WHERE exchange_rate IS NULL
   OR exchange_rate <= 0
   OR unit_price_eur IS NULL
   OR unit_price_eur <= 0
   OR total_cost_eur IS NULL
   OR total_cost_eur < 0
   OR landed_unit_cost_eur IS NULL
   OR landed_unit_cost_eur < 0;
GO

-- Check table constraints
DBCC CHECKCONSTRAINTS WITH ALL_CONSTRAINTS;
GO

-- Reconcile quotation counts
SELECT
    (SELECT COUNT(*) FROM bronze.quotations) AS bronze_records,
    (SELECT COUNT(*) FROM silver.quotations) AS silver_records,
    (SELECT COUNT(*) FROM silver.quotations_quarantined) AS quarantined,
    (SELECT COUNT(*) FROM gold.fact_quotations) AS gold_records;
GO