
USE NESMA_Retail_DW;
GO


/* =========================================================
   1. CREATE STAGING SCHEMA
   ========================================================= */

IF NOT EXISTS
(
    SELECT 1
    FROM sys.schemas
    WHERE name = 'stg'
)
BEGIN
    EXEC('CREATE SCHEMA stg');
END;
GO


/* =========================================================
   2. CREATE STAGING TABLE
   ========================================================= */

IF OBJECT_ID('stg.retail_sales', 'U') IS NULL
BEGIN

    CREATE TABLE stg.retail_sales
    (
        StagingRowID
            BIGINT IDENTITY(1,1)
            CONSTRAINT PK_stg_retail_sales
            PRIMARY KEY,

        run_id
            UNIQUEIDENTIFIER NULL,

        version_number
            INT NULL,

        source_file
            NVARCHAR(500) NULL,

        InvoiceNo
            VARCHAR(50) NULL,

        StockCode
            VARCHAR(50) NULL,

        Description
            NVARCHAR(500) NULL,

        Quantity
            INT NULL,

        InvoiceDate
            DATETIME2(0) NULL,

        UnitPrice
            DECIMAL(18,4) NULL,

        CustomerID
            VARCHAR(50) NULL,

        Country
            NVARCHAR(100) NULL,

        SalesAmount
            DECIMAL(19,4) NULL,

        IsReturn
            BIT NULL,

        IsCancellation
            BIT NULL,

        LoadTimestamp
            DATETIME2(3)
            DEFAULT SYSDATETIME()
    );

END;
GO


/* =========================================================
   3. CREATE REJECTED RECORDS TABLE
   ========================================================= */

IF OBJECT_ID('stg.rejected_sales', 'U') IS NULL
BEGIN

    CREATE TABLE stg.rejected_sales
    (
        RejectedRowID
            BIGINT IDENTITY(1,1)
            CONSTRAINT PK_stg_rejected_sales
            PRIMARY KEY,

        run_id
            UNIQUEIDENTIFIER NULL,

        version_number
            INT NULL,

        source_file
            NVARCHAR(500) NULL,

        InvoiceNo
            VARCHAR(50) NULL,

        StockCode
            VARCHAR(50) NULL,

        Description
            NVARCHAR(500) NULL,

        Quantity
            VARCHAR(50) NULL,

        InvoiceDate
            VARCHAR(100) NULL,

        UnitPrice
            VARCHAR(100) NULL,

        CustomerID
            VARCHAR(50) NULL,

        Country
            NVARCHAR(100) NULL,

        RejectionReason
            VARCHAR(500) NOT NULL,

        RejectedAt
            DATETIME2(3)
            DEFAULT SYSDATETIME()
    );

END;
GO


/* =========================================================
   4. INSERT INVALID RECORDS INTO REJECTED TABLE
   ========================================================= */

INSERT INTO stg.rejected_sales
(
    run_id,
    version_number,
    source_file,

    InvoiceNo,
    StockCode,
    Description,
    Quantity,
    InvoiceDate,
    UnitPrice,
    CustomerID,
    Country,

    RejectionReason
)

SELECT

    r.run_id,
    r.version_number,
    r.source_file,

    s.InvoiceNo,
    s.StockCode,
    s.Description,
    s.Quantity,
    s.InvoiceDate,
    s.UnitPrice,
    s.CustomerID,
    s.Country,

    CASE

        WHEN NULLIF(
            LTRIM(RTRIM(s.InvoiceNo)),
            ''
        ) IS NULL
            THEN 'Missing InvoiceNo'

        WHEN NULLIF(
            LTRIM(RTRIM(s.StockCode)),
            ''
        ) IS NULL
            THEN 'Missing StockCode'

        WHEN TRY_CONVERT(
            INT,
            s.Quantity
        ) IS NULL
            THEN 'Invalid Quantity'

        WHEN TRY_CONVERT(
            DECIMAL(18,4),
            s.UnitPrice
        ) IS NULL
            THEN 'Invalid UnitPrice'

        WHEN TRY_CONVERT(
            DATETIME2,
            s.InvoiceDate
        ) IS NULL
            THEN 'Invalid InvoiceDate'

        WHEN TRY_CONVERT(
            DECIMAL(18,4),
            s.UnitPrice
        ) < 0
            THEN 'Negative UnitPrice'

        ELSE 'Validation failure'

    END

FROM raw.retail_sales s

CROSS JOIN
(
    SELECT TOP 1
        run_id,
        version_number,
        source_file
    FROM metadata.current_run
    ORDER BY created_at DESC
) r

WHERE

       NULLIF(
           LTRIM(RTRIM(s.InvoiceNo)),
           ''
       ) IS NULL

    OR NULLIF(
           LTRIM(RTRIM(s.StockCode)),
           ''
       ) IS NULL

    OR TRY_CONVERT(
           INT,
           s.Quantity
       ) IS NULL

    OR TRY_CONVERT(
           DECIMAL(18,4),
           s.UnitPrice
       ) IS NULL

    OR TRY_CONVERT(
           DATETIME2,
           s.InvoiceDate
       ) IS NULL

    OR TRY_CONVERT(
           DECIMAL(18,4),
           s.UnitPrice
       ) < 0;
GO


/* =========================================================
   5. CLEAN + VALIDATE + DEDUPLICATE + INSERT STAGING
   ========================================================= */

WITH CleanSource AS
(
    SELECT

        LTRIM(
            RTRIM(InvoiceNo)
        ) AS InvoiceNo,

        LTRIM(
            RTRIM(StockCode)
        ) AS StockCode,

        NULLIF(
            LTRIM(
                RTRIM(Description)
            ),
            ''
        ) AS Description,

        TRY_CONVERT(
            INT,
            Quantity
        ) AS Quantity,

        TRY_CONVERT(
            DATETIME2(0),
            InvoiceDate
        ) AS InvoiceDate,

        TRY_CONVERT(
            DECIMAL(18,4),
            UnitPrice
        ) AS UnitPrice,

        NULLIF(
            LTRIM(
                RTRIM(CustomerID)
            ),
            ''
        ) AS CustomerID,

        NULLIF(
            LTRIM(
                RTRIM(Country)
            ),
            ''
        ) AS Country

    FROM raw.retail_sales
),

ValidSource AS
(
    SELECT
        *
    FROM CleanSource

    WHERE

        InvoiceNo IS NOT NULL

        AND StockCode IS NOT NULL

        AND Quantity IS NOT NULL

        AND InvoiceDate IS NOT NULL

        AND UnitPrice IS NOT NULL

        AND UnitPrice >= 0
),

Deduplicated AS
(
    SELECT

        InvoiceNo,
        StockCode,
        Description,
        Quantity,
        InvoiceDate,
        UnitPrice,
        CustomerID,
        Country,

        ROW_NUMBER() OVER
        (
            PARTITION BY

                InvoiceNo,
                StockCode,
                Description,
                Quantity,
                InvoiceDate,
                UnitPrice,
                CustomerID,
                Country

            ORDER BY
                InvoiceNo
        ) AS rn

    FROM ValidSource
)

INSERT INTO stg.retail_sales
(
    run_id,
    version_number,
    source_file,

    InvoiceNo,
    StockCode,
    Description,
    Quantity,
    InvoiceDate,
    UnitPrice,
    CustomerID,
    Country,

    SalesAmount,
    IsReturn,
    IsCancellation
)

SELECT

    r.run_id,
    r.version_number,
    r.source_file,

    d.InvoiceNo,
    d.StockCode,
    d.Description,
    d.Quantity,
    d.InvoiceDate,
    d.UnitPrice,
    d.CustomerID,
    d.Country,

    CAST(
        d.Quantity * d.UnitPrice
        AS DECIMAL(19,4)
    ) AS SalesAmount,

    CASE
        WHEN d.Quantity < 0
            THEN 1
        ELSE 0
    END AS IsReturn,

    CASE
        WHEN d.InvoiceNo LIKE 'C%'
            THEN 1
        ELSE 0
    END AS IsCancellation

FROM Deduplicated d

CROSS JOIN
(
    SELECT TOP 1
        run_id,
        version_number,
        source_file
    FROM metadata.current_run
    ORDER BY created_at DESC
) r

WHERE d.rn = 1;
GO


/* =========================================================
   6. UPDATE LOAD TIMESTAMP
   ========================================================= */

UPDATE s
SET LoadTimestamp = SYSDATETIME()
FROM stg.retail_sales s
WHERE s.version_number =
(
    SELECT TOP 1
        version_number
    FROM metadata.current_run
    ORDER BY created_at DESC
)
AND s.LoadTimestamp IS NULL;
GO


/* =========================================================
   7. STAGING VERSION SUMMARY
   ========================================================= */

SELECT

    version_number,

    COUNT(*) AS staging_row_count,

    SUM(
        CASE
            WHEN IsReturn = 1
                THEN 1
            ELSE 0
        END
    ) AS return_count,

    SUM(
        CASE
            WHEN IsCancellation = 1
                THEN 1
            ELSE 0
        END
    ) AS cancellation_count,

    SUM(SalesAmount) AS total_sales_amount

FROM stg.retail_sales

WHERE version_number =
(
    SELECT TOP 1
        version_number
    FROM metadata.current_run
    ORDER BY created_at DESC
)

GROUP BY version_number;
GO