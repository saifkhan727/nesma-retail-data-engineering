import pyodbc

from .config import (
    SQL_SERVER,
    SQL_DATABASE,
    SQL_DRIVER,
    SQL_TRUST_SERVER_CERTIFICATE,
)


def get_connection():
    connection_string = (
        f"DRIVER={{{SQL_DRIVER}}};"
        f"SERVER={SQL_SERVER};"
        f"DATABASE={SQL_DATABASE};"
        "Trusted_Connection=yes;"
        "Encrypt=yes;"
        f"TrustServerCertificate="
        f"{SQL_TRUST_SERVER_CERTIFICATE};"
    )

    return pyodbc.connect(
        connection_string,
        autocommit=True
    )