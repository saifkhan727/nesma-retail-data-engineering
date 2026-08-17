from pathlib import Path
import os

from dotenv import load_dotenv


load_dotenv()


PROJECT_ROOT = Path(__file__).resolve().parents[1]

DATA_DIR = PROJECT_ROOT / "data"
RAW_DATA_DIR = DATA_DIR / "raw"
PROCESSED_DATA_DIR = DATA_DIR / "processed"
ARCHIVE_DATA_DIR = DATA_DIR / "archive"

REPORTS_DIR = PROJECT_ROOT / "reports"
ANALYTICS_REPORTS_DIR = REPORTS_DIR / "analytics"

SQL_DIR = PROJECT_ROOT / "sql"


DATASET_PATH = RAW_DATA_DIR / "online_retail.csv"


SQL_SERVER = os.getenv("SQL_SERVER", "localhost")
SQL_DATABASE = os.getenv(
    "SQL_DATABASE",
    "NESMA_Retail_DW"
)
SQL_DRIVER = os.getenv(
    "SQL_DRIVER",
    "ODBC Driver 18 for SQL Server"
)
SQL_TRUST_SERVER_CERTIFICATE = os.getenv(
    "SQL_TRUST_SERVER_CERTIFICATE",
    "yes"
)


RAW_SCHEMA = "raw"
RAW_TABLE = "retail_sales"

STG_SCHEMA = "stg"
STG_TABLE = "retail_sales"

DWH_SCHEMA = "dwh"


REPORTS_DIR.mkdir(
    parents=True,
    exist_ok=True
)

ANALYTICS_REPORTS_DIR.mkdir(
    parents=True,
    exist_ok=True
)