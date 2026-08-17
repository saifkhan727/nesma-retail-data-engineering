USE NESMA_Retail_DW;
GO

IF NOT EXISTS
(
    SELECT 1
    FROM sys.schemas
    WHERE name = 'raw'
)
BEGIN
    EXEC('CREATE SCHEMA raw');
END;
GO

IF OBJECT_ID('raw.retail_sales', 'U') IS NULL
BEGIN
    CREATE TABLE raw.retail_sales
    (
        InvoiceNo       VARCHAR(50) NULL,
        StockCode       VARCHAR(50) NULL,
        Description     NVARCHAR(500) NULL,
        Quantity        VARCHAR(50) NULL,
        InvoiceDate     VARCHAR(100) NULL,
        UnitPrice       VARCHAR(100) NULL,
        CustomerID      VARCHAR(50) NULL,
        Country         NVARCHAR(100) NULL
    );
END;
GO