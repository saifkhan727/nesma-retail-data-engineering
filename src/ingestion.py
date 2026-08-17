
import json
from datetime import datetime

import pandas as pd
from sqlalchemy import create_engine, text
from sqlalchemy.engine import URL

from .config import (
    DATASET_PATH,
    REPORTS_DIR,
    SQL_SERVER,
    SQL_DATABASE,
    SQL_DRIVER,
    SQL_TRUST_SERVER_CERTIFICATE,
    RAW_SCHEMA,
    RAW_TABLE,
)


EXPECTED_COLUMNS = [
    "InvoiceNo",
    "StockCode",
    "Description",
    "Quantity",
    "InvoiceDate",
    "UnitPrice",
    "CustomerID",
    "Country",
]


def create_engine_connection():

    connection_string = (
        f"DRIVER={{{SQL_DRIVER}}};"
        f"SERVER={SQL_SERVER};"
        f"DATABASE={SQL_DATABASE};"
        "Trusted_Connection=yes;"
        "Encrypt=yes;"
        f"TrustServerCertificate="
        f"{SQL_TRUST_SERVER_CERTIFICATE};"
    )

    url = URL.create(
        "mssql+pyodbc",
        query={
            "odbc_connect": connection_string
        }
    )

    return create_engine(
        url,
        fast_executemany=True
    )


def load_csv():

    if not DATASET_PATH.exists():
        raise FileNotFoundError(
            f"Dataset not found: {DATASET_PATH}"
        )

    df = pd.read_csv(
        DATASET_PATH,
        dtype=str,
        encoding="utf-8-sig"
    )

    df.columns = df.columns.str.strip()

    if list(df.columns) != EXPECTED_COLUMNS:
        raise ValueError(
            f"Unexpected columns.\n"
            f"Expected: {EXPECTED_COLUMNS}\n"
            f"Found: {list(df.columns)}"
        )

    return df


def generate_profile(df):

    profile = {
        "timestamp": datetime.now().isoformat(),
        "source_file": str(DATASET_PATH),
        "row_count": int(len(df)),
        "column_count": int(len(df.columns)),
        "columns": {}
    }

    for column in df.columns:

        profile["columns"][column] = {
            "null_count": int(
                df[column].isna().sum()
            ),
            "blank_count": int(
                df[column]
                .fillna("")
                .str.strip()
                .eq("")
                .sum()
            ),
            "unique_count": int(
                df[column].nunique(
                    dropna=True
                )
            )
        }

    with open(
        REPORTS_DIR / "profiling_report.json",
        "w",
        encoding="utf-8"
    ) as file:

        json.dump(
            profile,
            file,
            indent=4
        )

    profile_rows = []

    for column, values in profile["columns"].items():

        profile_rows.append(
            {
                "column": column,
                **values
            }
        )

    pd.DataFrame(
        profile_rows
    ).to_csv(
        REPORTS_DIR / "profiling_report.csv",
        index=False
    )


def truncate_raw(engine):

    with engine.begin() as connection:

        connection.execute(
            text(
                f"""
                TRUNCATE TABLE
                [{RAW_SCHEMA}].[{RAW_TABLE}]
                """
            )
        )


def load_raw(df, engine):

    df = df.where(
        pd.notna(df),
        None
    )

    df.to_sql(
        RAW_TABLE,
        con=engine,
        schema=RAW_SCHEMA,
        if_exists="append",
        index=False,
        chunksize=5000
    )


def validate_raw(df, engine):

    with engine.connect() as connection:

        database_count = connection.execute(
            text(
                f"""
                SELECT COUNT(*)
                FROM [{RAW_SCHEMA}].[{RAW_TABLE}]
                """
            )
        ).scalar()

    if database_count != len(df):

        raise RuntimeError(
            f"RAW validation failed. "
            f"CSV={len(df)}, "
            f"RAW={database_count}"
        )

    print(
        f"RAW validation passed: "
        f"{database_count:,} rows"
    )


def main():

    print("Loading source CSV...")

    df = load_csv()

    print(
        f"Source rows: {len(df):,}"
    )

    print("Generating profiling report...")

    generate_profile(df)

    print("Connecting to SQL Server...")

    engine = create_engine_connection()

    print("Truncating RAW table...")

    truncate_raw(engine)

    print("Loading RAW table...")

    load_raw(
        df,
        engine
    )

    print("Validating RAW table...")

    validate_raw(
        df,
        engine
    )

    print("Ingestion completed.")


if __name__ == "__main__":
    main()