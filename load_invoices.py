import csv
import getpass
from pathlib import Path

import mysql.connector


DATABASE_NAME = "supplier info"
DATA_DIRECTORY = Path(__file__).resolve().parent / "data"

COLUMN_TYPES = {
    "receipt_line_id": "VARCHAR(64)",
    "po_id": "VARCHAR(64)",
    "po_line_no": "BIGINT",
    "received_date": "DATE",
    "accepted_qty": "BIGINT",
    "invoice_id": "VARCHAR(64)",
    "supplier_id": "VARCHAR(64)",
    "supplier_invoice_no": "VARCHAR(255)",
    "invoice_date": "DATE",
    "posted_date": "DATE",
    "currency": "VARCHAR(8)",
    "invoice_line_no": "BIGINT",
    "billed_qty": "BIGINT",
    "invoice_unit_price_inr": "BIGINT",
    "po_date": "DATE",
    "site_code": "VARCHAR(32)",
    "sku": "VARCHAR(64)",
    "item_description": "TEXT",
    "ordered_qty": "BIGINT",
    "po_unit_price_inr": "BIGINT",
    "supplier_name": "TEXT",
    "supplier_city": "TEXT",
}

PRIMARY_KEYS = {
    "goods_receipt_lines": ("receipt_line_id",),
    "invoices": ("invoice_id",),
    "invoice_lines": ("invoice_id", "invoice_line_no"),
    "purchase_orders": ("po_id",),
    "purchase_order_lines": ("po_id", "po_line_no"),
    "suppliers": ("supplier_id",),
}


def connect_to_mysql(host, user, password, database=None):
    return mysql.connector.connect(
        host=host,
        user=user,
        password=password,
        database=database or None,
    )


def _quote_identifier(identifier):
    return f"`{identifier.replace('`', '``')}`"


def _read_csv_tables(data_directory) -> list[tuple[str, list[tuple[str, str]], list[list[str]]]]:
    data_directory = Path(data_directory)
    csv_files = sorted(data_directory.glob("*.csv"))
    if not csv_files:
        raise FileNotFoundError(f"No CSV files found in {data_directory}")

    tables = []
    for csv_file in csv_files:
        table_name = csv_file.stem
        columns = []
        rows = []
        with csv_file.open("r", encoding="utf-8-sig", newline="") as csv_stream:
            reader = csv.reader(csv_stream)
            headers = next(reader, None)
            if not headers:
                raise ValueError(f"{csv_file} is empty or has no header row")
            if len(headers) != len(set(headers)):
                raise ValueError(f"{csv_file} contains duplicate column names")
            for header in headers:
                if header not in COLUMN_TYPES:
                    raise ValueError(f"Unsupported column {header!r} in {csv_file}")
                columns.append((header, COLUMN_TYPES[header]))
            for row_number, row in enumerate(reader, start=2):
                if not row:
                    continue
                if len(row) != len(headers):
                    raise ValueError(
                        f"{csv_file}, row {row_number}: expected {len(headers)} "
                        f"columns, found {len(row)}"
                    )
                rows.append(row)
        if table_name not in PRIMARY_KEYS:
            raise ValueError(f"No primary key is defined for table {table_name!r}")
        tables.append((table_name, columns, rows))

    return tables


def create_tables(connection, data_directory=DATA_DIRECTORY):
    """Create the database tables and return their CSV columns and rows."""
    tables = _read_csv_tables(data_directory)
    cursor = connection.cursor()
    try:
        cursor.execute(
            f"CREATE DATABASE IF NOT EXISTS {_quote_identifier(DATABASE_NAME)} "
            "CHARACTER SET utf8mb4"
        )
        cursor.execute(f"USE {_quote_identifier(DATABASE_NAME)}")

        cursor.execute("SHOW TABLES")
        existing_tables = {row[0] for row in cursor.fetchall()}
        collisions = existing_tables.intersection(
            table_name for table_name, _, _ in tables
        )
        if collisions:
            names = ", ".join(sorted(collisions))
            overwrite = input(
                f"Tables already exist in {DATABASE_NAME!r}: {names}. "
                f"Overwrite? (y/N): "
            )
            if overwrite.lower() != "y":
                raise RuntimeError(
                    f"Refusing to overwrite existing tables in "
                    f"{DATABASE_NAME!r}: {names}"
                )
            else:
                for table_name in collisions:
                    cursor.execute(f"DROP TABLE {_quote_identifier(table_name)}")
            

        for table_name, columns, rows in tables:
            column_definitions = [
                f"{_quote_identifier(name)} {column_type}"
                for name, column_type in columns
            ]
            primary_key = ", ".join(
                _quote_identifier(name) for name in PRIMARY_KEYS[table_name]
            )
            column_definitions.append(f"PRIMARY KEY ({primary_key})")
            cursor.execute(
                f"CREATE TABLE {_quote_identifier(table_name)} "
                f"({', '.join(column_definitions)})"
            )

        connection.commit()
    except Exception:
        connection.rollback()
        raise
    finally:
        cursor.close()

    return tables


def insert_rows(connection, tables):
    """Insert the CSV rows returned by create_tables into their tables."""
    cursor = connection.cursor()
    try:
        cursor.execute(f"USE {_quote_identifier(DATABASE_NAME)}")
        for table_name, columns, rows in tables:
            if rows:
                column_names = ", ".join(
                    _quote_identifier(name) for name, _ in columns
                )
                placeholders = ", ".join(["%s"] * len(columns))
                cursor.executemany(
                    f"INSERT INTO {_quote_identifier(table_name)} "
                    f"({column_names}) VALUES ({placeholders})",
                    rows,
                )

        connection.commit()
    except Exception:
        connection.rollback()
        raise
    finally:
        cursor.close()

    return {table_name: len(rows) for table_name, _, rows in tables}


def load_data_to_mysql(connection, data_directory=DATA_DIRECTORY):
    """Create tables and load all CSV rows into the supplier info database."""
    tables = create_tables(connection, data_directory)
    return insert_rows(connection, tables)


def main():
    host = input("MySQL host [localhost]: ").strip() or "localhost"
    user = input("MySQL user: ").strip()
    password = getpass.getpass("MySQL password: ", echo_char="*")

    connection = connect_to_mysql(host, user, password)
    try:
        loaded_rows = load_data_to_mysql(connection)
        print(f"Loaded {sum(loaded_rows.values())} rows into {DATABASE_NAME!r}:")
        for table_name, row_count in loaded_rows.items():
            print(f"  {table_name}: {row_count}")
    finally:
        connection.close()



if __name__ == "__main__":
    main()