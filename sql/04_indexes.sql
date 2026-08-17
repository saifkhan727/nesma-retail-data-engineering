USE NESMA_Retail_DW;
GO

IF NOT EXISTS
(
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IX_fact_sales_customer'
      AND object_id = OBJECT_ID('dwh.fact_sales')
)
BEGIN

    CREATE INDEX IX_fact_sales_customer
    ON dwh.fact_sales(customer_key);

END;
GO


IF NOT EXISTS
(
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IX_fact_sales_product'
      AND object_id = OBJECT_ID('dwh.fact_sales')
)
BEGIN

    CREATE INDEX IX_fact_sales_product
    ON dwh.fact_sales(product_key);

END;
GO


IF NOT EXISTS
(
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IX_fact_sales_date'
      AND object_id = OBJECT_ID('dwh.fact_sales')
)
BEGIN

    CREATE INDEX IX_fact_sales_date
    ON dwh.fact_sales(date_key);

END;
GO


IF NOT EXISTS
(
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IX_fact_sales_invoice'
      AND object_id = OBJECT_ID('dwh.fact_sales')
)
BEGIN

    CREATE INDEX IX_fact_sales_invoice
    ON dwh.fact_sales(invoice_no);

END;
GO