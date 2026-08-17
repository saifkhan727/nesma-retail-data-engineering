USE NESMA_Retail_DW;
GO

IF NOT EXISTS
(
    SELECT 1
    FROM sys.schemas
    WHERE name = 'dwh'
)
BEGIN
    EXEC('CREATE SCHEMA dwh');
END;
GO

IF OBJECT_ID('dwh.fact_sales', 'U') IS NOT NULL
    DROP TABLE dwh.fact_sales;
GO

IF OBJECT_ID('dwh.dim_product', 'U') IS NOT NULL
    DROP TABLE dwh.dim_product;
GO

IF OBJECT_ID('dwh.dim_customer', 'U') IS NOT NULL
    DROP TABLE dwh.dim_customer;
GO

IF OBJECT_ID('dwh.dim_date', 'U') IS NOT NULL
    DROP TABLE dwh.dim_date;
GO


CREATE TABLE dwh.dim_product
(
    product_key     INT IDENTITY(1,1)
        CONSTRAINT PK_dim_product PRIMARY KEY,

    stock_code      VARCHAR(50) NOT NULL,

    description     NVARCHAR(500) NULL,

    CONSTRAINT UQ_dim_product_stock_code
        UNIQUE (stock_code)
);
GO


CREATE TABLE dwh.dim_customer
(
    customer_key    INT IDENTITY(1,1)
        CONSTRAINT PK_dim_customer PRIMARY KEY,

    customer_id     VARCHAR(50) NOT NULL,

    country         NVARCHAR(100) NULL,

    CONSTRAINT UQ_dim_customer_customer_id
        UNIQUE (customer_id)
);
GO


CREATE TABLE dwh.dim_date
(
    date_key        INT
        CONSTRAINT PK_dim_date PRIMARY KEY,

    full_date       DATE NOT NULL,

    day             INT NOT NULL,

    day_of_week     INT NOT NULL,

    day_name        VARCHAR(20) NOT NULL,

    week_number     INT NOT NULL,

    month           INT NOT NULL,

    month_name      VARCHAR(20) NOT NULL,

    quarter         INT NOT NULL,

    year            INT NOT NULL,

    CONSTRAINT UQ_dim_date_full_date
        UNIQUE (full_date)
);
GO


CREATE TABLE dwh.fact_sales
(
    sales_key          BIGINT IDENTITY(1,1)
        CONSTRAINT PK_fact_sales PRIMARY KEY,

    invoice_no         VARCHAR(50) NOT NULL,

    product_key        INT NOT NULL,

    customer_key       INT NULL,

    date_key           INT NOT NULL,

    quantity           INT NOT NULL,

    unit_price         DECIMAL(18,4) NOT NULL,

    sales_amount       DECIMAL(19,4) NOT NULL,

    is_return          BIT NOT NULL,

    is_cancellation    BIT NOT NULL,

    load_timestamp     DATETIME2(0)
        DEFAULT SYSDATETIME(),

    CONSTRAINT FK_fact_sales_product
        FOREIGN KEY (product_key)
        REFERENCES dwh.dim_product(product_key),

    CONSTRAINT FK_fact_sales_customer
        FOREIGN KEY (customer_key)
        REFERENCES dwh.dim_customer(customer_key),

    CONSTRAINT FK_fact_sales_date
        FOREIGN KEY (date_key)
        REFERENCES dwh.dim_date(date_key)
);
GO


INSERT INTO dwh.dim_product
(
    stock_code,
    description
)
SELECT
    StockCode,
    MAX(Description)
FROM stg.retail_sales
GROUP BY StockCode;
GO


INSERT INTO dwh.dim_customer
(
    customer_id,
    country
)
SELECT
    CustomerID,
    MAX(Country)
FROM stg.retail_sales
WHERE CustomerID IS NOT NULL
GROUP BY CustomerID;
GO


INSERT INTO dwh.dim_date
(
    date_key,
    full_date,
    day,
    day_of_week,
    day_name,
    week_number,
    month,
    month_name,
    quarter,
    year
)
SELECT DISTINCT

    CONVERT(
        INT,
        CONVERT(
            VARCHAR(8),
            CAST(InvoiceDate AS DATE),
            112
        )
    ),

    CAST(InvoiceDate AS DATE),

    DAY(InvoiceDate),

    DATEPART(WEEKDAY, InvoiceDate),

    DATENAME(WEEKDAY, InvoiceDate),

    DATEPART(WEEK, InvoiceDate),

    MONTH(InvoiceDate),

    DATENAME(MONTH, InvoiceDate),

    DATEPART(QUARTER, InvoiceDate),

    YEAR(InvoiceDate)

FROM stg.retail_sales;
GO


INSERT INTO dwh.fact_sales
(
    invoice_no,
    product_key,
    customer_key,
    date_key,
    quantity,
    unit_price,
    sales_amount,
    is_return,
    is_cancellation
)
SELECT
    s.InvoiceNo,

    p.product_key,

    c.customer_key,

    CONVERT(
        INT,
        CONVERT(
            VARCHAR(8),
            CAST(s.InvoiceDate AS DATE),
            112
        )
    ),

    s.Quantity,

    s.UnitPrice,

    s.SalesAmount,

    s.IsReturn,

    s.IsCancellation

FROM stg.retail_sales s

INNER JOIN dwh.dim_product p
    ON s.StockCode = p.stock_code

LEFT JOIN dwh.dim_customer c
    ON s.CustomerID = c.customer_id;
GO