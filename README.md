# NESMA Retail Data Engineering

End-to-end retail data engineering pipeline using **Python, Pandas, SQL Server, SSMS, pyodbc, and a star-schema data warehouse**.

## Architecture

```text
Online Retail CSV
       |
       v
Python / Pandas
       |
       v
Data Profiling
       |
       v
RAW
raw.retail_sales
       |
       v
STG
stg.retail_sales
       |
       +--> stg.rejected_sales
       |
       v
Transformation
       |
       v
DWH
 |-- dim_product
 |-- dim_customer
 |-- dim_date
 `-- fact_sales
       |
       v
Data Quality + Metadata + Lineage
```

## Project Structure

```text
nesma-retail-data-engineering/
|
+-- data/
|   +-- raw/
|   +-- processed/
|   `-- archive/
|
+-- reports/
|
+-- src/
|   +-- config.py
|   +-- database.py
|   +-- ingestion.py
|   +-- sql_runner.py
|   +-- versioning.py
|   `-- etl.py
|
+-- sql/
|   +-- 00_metadata.sql
|   +-- 01_raw_schema.sql
|   +-- 02_staging_transform.sql
|   +-- 03_warehouse_schema.sql
|   `-- 04_indexes.sql
|
+-- metadata/
|   +-- data_dictionary.csv
|   `-- lineage.json
|
+-- tests/
+-- requirements.txt
+-- .env
+-- .gitignore
`-- README.md
```

## Technology

- Python 3.10+
- Pandas
- Microsoft SQL Server
- SQL Server Management Studio (SSMS)
- ODBC Driver 18 for SQL Server
- pyodbc
- python-dotenv

## Database Layers

### RAW

```text
raw.retail_sales
```

Stores the current source snapshot. The RAW load uses `TRUNCATE` before loading the current source.

### STG

```text
stg.retail_sales
stg.rejected_sales
```

Handles:

- Cleaning
- Type conversion
- Validation
- Duplicate removal
- Rejected records
- `SalesAmount = Quantity * UnitPrice`
- Return detection
- Cancellation detection

Version information is maintained through the metadata/run system.

### DWH

Star schema:

```text
                 dim_customer
                      |
                      |
dim_product ---- fact_sales ---- dim_date
```

Tables:

```text
dwh.dim_product
dwh.dim_customer
dwh.dim_date
dwh.fact_sales
```

Dimensions use `MERGE`; transaction facts use `INSERT`.

## Metadata and Versioning

The pipeline maintains:

```text
metadata.etl_run
metadata.current_run
metadata.data_quality
metadata.data_lineage
```

Run information includes:

```text
run_id
version_number
source_file
source_file_hash
row counts
pipeline timestamps
status
error information
```

The source file hash uses SHA-256 for traceability.

## ETL Flow

```text
STEP 0  Metadata setup
STEP 1  Create ETL run/version
STEP 2  Load RAW
STEP 3  Clean/transform STG
STEP 4  Load DWH
STEP 5  Create indexes
STEP 6  Validate row counts
STEP 7  Record quality + lineage
STEP 8  Complete ETL run
```

# How to Run

## 1. Open PowerShell

```powershell
cd D:\Data-Engineering\nesma-retail-data-engineering
```

## 2. Activate Virtual Environment

```powershell
.\.venv\Scripts\Activate.ps1
```

After activation you should see:

```text
(.venv) PS D:\Data-Engineering\nesma-retail-data-engineering>
```

## 3. Install Dependencies

First setup only:

```powershell
python -m pip install --upgrade pip
pip install -r requirements.txt
```

## 4. Configure `.env`

Set the SQL Server connection values expected by `src/database.py`.

Do not commit `.env`.

## 5. Run the Complete Pipeline

```powershell
python -m src.etl
```

**This is the main command.**

Do not normally run:

```powershell
python src/etl.py
```

because the project uses package imports.

## Complete Run Script

For convenience, the normal PowerShell sequence is:

```powershell
cd D:\Data-Engineering\nesma-retail-data-engineering
.\.venv\Scripts\Activate.ps1
python -m src.etl
```

## Verify the Load

Run in SSMS:

```sql
USE NESMA_Retail_DW;
GO

SELECT
    'RAW' AS LayerName,
    COUNT(*) AS TotalRows
FROM raw.retail_sales

UNION ALL

SELECT
    'STG',
    COUNT(*)
FROM stg.retail_sales

UNION ALL

SELECT
    'REJECTED',
    COUNT(*)
FROM stg.rejected_sales

UNION ALL

SELECT
    'FACT',
    COUNT(*)
FROM dwh.fact_sales;
```

Check ETL history:

```sql
SELECT *
FROM metadata.etl_run
ORDER BY version_number DESC;
```

Check current run:

```sql
SELECT *
FROM metadata.current_run;
```

## Current Development Validation

One successful development validation produced:

```text
STG        2,146,556
REJECTED          10
FACT       2,146,556
```

These are development-run values, not fixed expected values for future datasets.

## Troubleshooting

### `No module named dotenv`

```powershell
pip install python-dotenv
```

### `No module named pyodbc`

```powershell
pip install pyodbc
```

Also verify ODBC Driver 18 for SQL Server is installed.

### `No module named src`

Run from the project root:

```powershell
python -m src.etl
```

not:

```powershell
python src/etl.py
```

### SQL `Invalid column name`

Check the actual database schema in SSMS:

```sql
SELECT
    TABLE_SCHEMA,
    TABLE_NAME,
    COLUMN_NAME,
    DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA IN ('raw', 'stg', 'dwh', 'metadata')
ORDER BY
    TABLE_SCHEMA,
    TABLE_NAME,
    ORDINAL_POSITION;
```

Avoid repeatedly dropping tables to fix schema mismatches.
