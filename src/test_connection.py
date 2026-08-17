import pyodbc


SERVER = r"localhost"
DATABASE = "NESMA_Retail_DW"
DRIVER = "ODBC Driver 18 for SQL Server"


connection_string = (
    f"DRIVER={{{DRIVER}}};"
    f"SERVER={SERVER};"
    f"DATABASE={DATABASE};"
    "Trusted_Connection=yes;"
    "TrustServerCertificate=yes;"
)


try:
    connection = pyodbc.connect(connection_string)

    cursor = connection.cursor()
    cursor.execute("SELECT @@SERVERNAME, DB_NAME();")

    server_name, database_name = cursor.fetchone()

    print(f"Connected to server: {server_name}")
    print(f"Connected to database: {database_name}")

    cursor.close()
    connection.close()

except pyodbc.Error as error:
    print("Database connection failed.")
    print(error)