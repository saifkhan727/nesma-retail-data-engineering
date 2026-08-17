# # NESMA Retail Data Engineering
# # Main ETL Pipeline


from datetime import datetime
import pandas as pd

from .config import (
    SQL_DIR,
    REPORTS_DIR,
    DATASET_PATH,
)

from .sql_runner import execute_sql_file
from .ingestion import main as run_ingestion
from .database import get_connection

from .versioning import (
    create_run_context,
    complete_run,
    fail_run,
)


PIPELINE_LOG = REPORTS_DIR / "pipeline.log"


def log(message):

    timestamp = datetime.now().strftime(
        "%Y-%m-%d %H:%M:%S"
    )

    line = f"[{timestamp}] {message}"

    print(line)

    with open(
        PIPELINE_LOG,
        "a",
        encoding="utf-8"
    ) as file:
        file.write(line + "\n")


def get_source_row_count():

    df = pd.read_csv(
        DATASET_PATH,
        dtype=str,
        encoding="utf-8-sig"
    )

    return len(df)

def get_database_counts():

    queries = {
        "raw_rows":
            """
            SELECT COUNT(*)
            FROM raw.retail_sales
            """,

        "staging_rows":
            """
            SELECT COUNT(*)
            FROM stg.retail_sales
            """,

        "rejected_rows":
            """
            SELECT COUNT(*)
            FROM stg.rejected_sales
            """,

        "product_rows":
            """
            SELECT COUNT(*)
            FROM dwh.dim_product
            """,

        "customer_rows":
            """
            SELECT COUNT(*)
            FROM dwh.dim_customer
            """,

        "date_rows":
            """
            SELECT COUNT(*)
            FROM dwh.dim_date
            """,

        "fact_rows":
            """
            SELECT COUNT(*)
            FROM dwh.fact_sales
            """
    }

    connection = get_connection()

    try:

        cursor = connection.cursor()

        results = {}

        for name, query in queries.items():

            cursor.execute(query)

            row = cursor.fetchone()

            results[name] = (
                int(row[0])
                if row and row[0] is not None
                else 0
            )

        cursor.close()

        return results

    finally:

        connection.close()


def save_metadata_metrics(
    run_id,
    counts
):

    connection = get_connection()

    try:

        cursor = connection.cursor()

        metrics = [
            (
                "SOURCE_ROW_COUNT",
                counts["raw_rows"],
                "PASS",
                "Rows loaded into RAW"
            ),
            (
                "STAGING_ROW_COUNT",
                counts["staging_rows"],
                "PASS",
                "Valid rows loaded into STG"
            ),
            (
                "REJECTED_ROW_COUNT",
                counts["rejected_rows"],
                "WARNING"
                if counts["rejected_rows"] > 0
                else "PASS",
                "Rows rejected during validation"
            ),
            (
                "DWH_FACT_ROW_COUNT",
                counts["fact_rows"],
                "PASS",
                "Fact rows loaded for current version"
            )
        ]

        for (
            metric_name,
            metric_value,
            metric_status,
            details
        ) in metrics:

            cursor.execute(
                """
                INSERT INTO metadata.data_quality
                (
                    run_id,
                    metric_name,
                    metric_value,
                    metric_status,
                    details
                )
                VALUES (?, ?, ?, ?, ?)
                """,
                str(run_id),
                metric_name,
                metric_value,
                metric_status,
                details
            )

        cursor.execute(
            """
            INSERT INTO metadata.data_lineage
            (
                run_id,
                source_object,
                staging_object,
                target_object,
                transformation,
                transformation_type
            )
            VALUES
            (
                ?,
                ?,
                ?,
                ?,
                ?,
                ?
            )
            """,
            str(run_id),
            "online_retail.csv",
            "stg.retail_sales",
            "dwh.fact_sales",
            (
                "Type validation, missing-value validation, "
                "duplicate removal, SalesAmount calculation, "
                "dimension lookup and warehouse loading"
            ),
            "ETL"
        )

        cursor.close()

    finally:
        connection.close()


def run_pipeline():

    start_time = datetime.now()

    run_context = None

    log("=" * 70)
    log("NESMA RETAIL DATA ENGINEERING PIPELINE")
    log("=" * 70)

    try:

        # --------------------------------------------------
        # STEP 0 — METADATA
        # --------------------------------------------------

        log(
            "STEP 0: Preparing metadata layer"
        )

        execute_sql_file(
            SQL_DIR / "00_metadata.sql"
        )

        # --------------------------------------------------
        # STEP 1 — CREATE VERSION
        # --------------------------------------------------

        log(
            "STEP 1: Creating ETL run and dataset version"
        )

        source_row_count = get_source_row_count()

        run_context = create_run_context(
            source_file=DATASET_PATH,
            source_row_count=source_row_count
        )

        log(
            f"Run ID: {run_context['run_id']}"
        )

        log(
            f"Dataset version: "
            f"{run_context['version_number']}"
        )

        log(
            f"Source rows: {source_row_count:,}"
        )

        # --------------------------------------------------
        # STEP 2 — RAW
        # --------------------------------------------------

        log(
            "STEP 2: Loading RAW layer"
        )

        execute_sql_file(
            SQL_DIR / "01_raw_schema.sql"
        )

        run_ingestion()

        # --------------------------------------------------
        # STEP 3 — STAGING
        # --------------------------------------------------

        log(
            "STEP 3: Cleaning and loading STG"
        )

        execute_sql_file(
            SQL_DIR / "02_staging_transform.sql"
        )

        # --------------------------------------------------
        # STEP 4 — DWH
        # --------------------------------------------------

        log(
            "STEP 4: MERGE dimensions and INSERT facts"
        )

        execute_sql_file(
            SQL_DIR / "03_warehouse_schema.sql"
        )

        # --------------------------------------------------
        # STEP 5 — INDEXES
        # --------------------------------------------------

        log(
            "STEP 5: Creating indexes"
        )

        execute_sql_file(
            SQL_DIR / "04_indexes.sql"
        )

        # --------------------------------------------------
        # STEP 6 — VALIDATION
        # --------------------------------------------------

        log(
            "STEP 6: Validating current dataset version"
        )

        counts = get_database_counts()

        for name, value in counts.items():

            log(
                f"{name}: {value:,}"
            )

        # --------------------------------------------------
        # STEP 7 — METADATA
        # --------------------------------------------------

        log(
            "STEP 7: Recording data quality and lineage"
        )

        save_metadata_metrics(
            run_context["run_id"],
            counts
        )

        # --------------------------------------------------
        # STEP 8 — COMPLETE VERSION
        # --------------------------------------------------

        complete_run(
            run_id=run_context["run_id"],
            staging_row_count=counts["staging_rows"],
            rejected_row_count=counts["rejected_rows"],
            dwh_row_count=counts["fact_rows"]
        )

        duration = (
            datetime.now() - start_time
        )

        log("=" * 70)
        log(
            f"PIPELINE SUCCESSFUL"
        )
        log(
            f"Version: "
            f"{run_context['version_number']}"
        )
        log(
            f"Duration: {duration}"
        )
        log("=" * 70)

    except Exception as error:

        log("=" * 70)
        log(
            f"PIPELINE FAILED: {error}"
        )
        log("=" * 70)

        if run_context:

            fail_run(
                run_context["run_id"],
                str(error)
            )

        raise


if __name__ == "__main__":
    run_pipeline()