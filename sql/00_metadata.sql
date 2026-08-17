USE NESMA_Retail_DW;
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.schemas
    WHERE name = 'metadata'
)
BEGIN
    EXEC('CREATE SCHEMA metadata');
END;
GO


/* =========================================================
   ETL RUN / DATASET VERSION
   ========================================================= */

IF OBJECT_ID('metadata.etl_run', 'U') IS NULL
BEGIN
    CREATE TABLE metadata.etl_run
    (
        run_id              UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT PK_metadata_etl_run PRIMARY KEY,

        version_number      INT NOT NULL,

        source_file         NVARCHAR(500) NOT NULL,

        source_file_hash    CHAR(64) NOT NULL,

        source_row_count    BIGINT NULL,

        staging_row_count   BIGINT NULL,

        rejected_row_count  BIGINT NULL,

        dwh_row_count       BIGINT NULL,

        pipeline_start      DATETIME2(3) NOT NULL,

        pipeline_end        DATETIME2(3) NULL,

        status              VARCHAR(20) NOT NULL,

        error_message       NVARCHAR(MAX) NULL,

        is_current          BIT NOT NULL
            CONSTRAINT DF_etl_run_is_current DEFAULT 0
    );
END;
GO


IF NOT EXISTS
(
    SELECT 1
    FROM sys.indexes
    WHERE name = 'UX_etl_run_version'
      AND object_id = OBJECT_ID('metadata.etl_run')
)
BEGIN
    CREATE UNIQUE INDEX UX_etl_run_version
    ON metadata.etl_run(version_number);
END;
GO


IF NOT EXISTS
(
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IX_etl_run_hash'
      AND object_id = OBJECT_ID('metadata.etl_run')
)
BEGIN
    CREATE INDEX IX_etl_run_hash
    ON metadata.etl_run(source_file_hash);
END;
GO


IF NOT EXISTS
(
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IX_etl_run_status'
      AND object_id = OBJECT_ID('metadata.etl_run')
)
BEGIN
    CREATE INDEX IX_etl_run_status
    ON metadata.etl_run(status);
END;
GO


/* =========================================================
   DATA LINEAGE
   ========================================================= */

IF OBJECT_ID('metadata.data_lineage', 'U') IS NULL
BEGIN
    CREATE TABLE metadata.data_lineage
    (
        lineage_id          BIGINT IDENTITY(1,1)
            CONSTRAINT PK_data_lineage PRIMARY KEY,

        run_id              UNIQUEIDENTIFIER NOT NULL,

        source_object       NVARCHAR(500) NOT NULL,

        staging_object      NVARCHAR(500) NULL,

        target_object       NVARCHAR(500) NULL,

        transformation      NVARCHAR(1000) NULL,

        transformation_type VARCHAR(100) NULL,

        created_at           DATETIME2(3)
            CONSTRAINT DF_lineage_created_at
            DEFAULT SYSDATETIME(),

        CONSTRAINT FK_lineage_run
            FOREIGN KEY (run_id)
            REFERENCES metadata.etl_run(run_id)
    );
END;
GO


/* =========================================================
   DATA QUALITY METRICS
   ========================================================= */

IF OBJECT_ID('metadata.data_quality', 'U') IS NULL
BEGIN
    CREATE TABLE metadata.data_quality
    (
        quality_id          BIGINT IDENTITY(1,1)
            CONSTRAINT PK_data_quality PRIMARY KEY,

        run_id              UNIQUEIDENTIFIER NOT NULL,

        metric_name         VARCHAR(100) NOT NULL,

        metric_value        DECIMAL(19,4) NULL,

        metric_status       VARCHAR(20) NOT NULL,

        details             NVARCHAR(1000) NULL,

        created_at           DATETIME2(3)
            DEFAULT SYSDATETIME(),

        CONSTRAINT FK_quality_run
            FOREIGN KEY (run_id)
            REFERENCES metadata.etl_run(run_id)
    );
END;
GO


/* =========================================================
   CURRENT RUN CONTEXT
   ========================================================= */

IF OBJECT_ID('metadata.current_run', 'U') IS NULL
BEGIN
    CREATE TABLE metadata.current_run
    (
        run_id              UNIQUEIDENTIFIER NOT NULL,

        version_number      INT NOT NULL,

        source_file         NVARCHAR(500) NOT NULL,

        source_file_hash    CHAR(64) NOT NULL,

        created_at          DATETIME2(3)
            DEFAULT SYSDATETIME()
    );
END;
GO