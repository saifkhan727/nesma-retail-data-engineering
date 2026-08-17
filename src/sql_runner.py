from pathlib import Path
import re

from .database import get_connection


def split_sql_batches(sql_text):

    return re.split(
        r"^\s*GO\s*(?:--.*)?$",
        sql_text,
        flags=re.MULTILINE | re.IGNORECASE
    )


def execute_sql_file(sql_file: Path):

    if not sql_file.exists():
        raise FileNotFoundError(
            f"SQL file not found: {sql_file}"
        )

    sql_text = sql_file.read_text(
        encoding="utf-8-sig"
    )

    batches = split_sql_batches(sql_text)

    connection = get_connection()

    try:
        cursor = connection.cursor()

        for number, batch in enumerate(
            batches,
            start=1
        ):
            batch = batch.strip()

            if not batch:
                continue

            try:
                cursor.execute(batch)

            except Exception as error:
                raise RuntimeError(
                    f"SQL execution failed.\n"
                    f"File: {sql_file.name}\n"
                    f"Batch: {number}\n"
                    f"Error: {error}"
                )

        cursor.close()

    finally:
        connection.close()