-- Create project database
IF DB_ID('EuropeanProcurementDB') IS NULL
    CREATE DATABASE EuropeanProcurementDB;
GO

-- Select project database
USE EuropeanProcurementDB;
GO

-- Verify database
SELECT DB_NAME() AS CurrentDatabase;
GO

-- Create bronze schema
IF SCHEMA_ID('bronze') IS NULL
    EXEC('CREATE SCHEMA bronze');
GO

-- Create silver schema
IF SCHEMA_ID('silver') IS NULL
    EXEC('CREATE SCHEMA silver');
GO

-- Create gold schema
IF SCHEMA_ID('gold') IS NULL
    EXEC('CREATE SCHEMA gold');
GO

-- Verify schemas
SELECT name
FROM sys.schemas
WHERE name IN ('bronze', 'silver', 'gold');
GO