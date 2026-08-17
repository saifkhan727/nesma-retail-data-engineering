import hashlib
import uuid

from pathlib import Path

from .database import get_connection


def calculate_file_hash(file_path: Path) -> str:

    sha256 = hashlib.sha256()

    with open(file_path, "rb") as file:

        for chunk in iter(
            lambda: file.read(1024 * 1024),
            b""
        ):
            sha256.update(chunk)

    return sha256.hexdigest()


def create_run_context(
    source_file: Path,
    source_row_count: int
):

    run_id = uuid.uuid4()

    source_hash = calculate_file_hash(
        source_file
    )

    connection = get_connection()

    try:

        cursor = connection.cursor()

        cursor.execute(
            """
            SELECT
                ISNULL(
                    MAX(version_number),
                    0
                ) + 1
            FROM metadata.etl_run
            """
        )

        version_number = cursor.fetchone()[0]

        cursor.execute(
            """
            UPDATE metadata.etl_run
            SET is_current = 0
            WHERE is_current = 1
            """
        )

        cursor.execute(
            """
            INSERT INTO metadata.etl_run
            (
                run_id,
                version_number,
                source_file,
                source_file_hash,
                source_row_count,
                pipeline_start,
                status,
                is_current
            )
            VALUES
            (
                ?,
                ?,
                ?,
                ?,
                ?,
                SYSDATETIME(),
                'RUNNING',
                1
            )
            """,
            str(run_id),
            version_number,
            str(source_file),
            source_hash,
            source_row_count
        )

        cursor.execute(
            """
            DELETE FROM metadata.current_run
            """
        )

        cursor.execute(
            """
            INSERT INTO metadata.current_run
            (
                run_id,
                version_number,
                source_file,
                source_file_hash
            )
            VALUES (?, ?, ?, ?)
            """,
            str(run_id),
            version_number,
            str(source_file),
            source_hash
        )

        cursor.close()

        return {
            "run_id": run_id,
            "version_number": int(version_number),
            "source_file": str(source_file),
            "source_file_hash": source_hash
        }

    finally:
        connection.close()


def complete_run(
    run_id,
    staging_row_count,
    rejected_row_count,
    dwh_row_count
):

    connection = get_connection()

    try:

        cursor = connection.cursor()

        cursor.execute(
            """
            UPDATE metadata.etl_run
            SET
                staging_row_count = ?,
                rejected_row_count = ?,
                dwh_row_count = ?,
                pipeline_end = SYSDATETIME(),
                status = 'SUCCESS'
            WHERE run_id = ?
            """,
            staging_row_count,
            rejected_row_count,
            dwh_row_count,
            str(run_id)
        )

        cursor.close()

    finally:
        connection.close()


def fail_run(run_id, error_message):

    connection = get_connection()

    try:

        cursor = connection.cursor()

        cursor.execute(
            """
            UPDATE metadata.etl_run
            SET
                pipeline_end = SYSDATETIME(),
                status = 'FAILED',
                error_message = ?,
                is_current = 0
            WHERE run_id = ?
            """,
            str(error_message),
            str(run_id)
        )

        cursor.close()

    finally:
        connection.close()