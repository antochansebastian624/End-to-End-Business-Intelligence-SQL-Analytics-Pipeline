"""Download the pinned Olist snapshot, build DuckDB, run every SQL file.

Usage: python src/pipeline.py
"""
import hashlib
import re
import urllib.request
from pathlib import Path

import duckdb

ROOT = Path(__file__).resolve().parents[1]
RAW = ROOT / "data" / "raw"
DB = ROOT / "data" / "olist.duckdb"
TABLES_DIR = ROOT / "reports" / "tables"
COMMIT = "d9e49802f3e92d09ee94ab9ccc5e457f207a8959"
BASE = f"https://raw.githubusercontent.com/olist/work-at-olist-data/{COMMIT}/datasets"

# file name -> (table name, sha256)
FILES = {
    "olist_orders_dataset.csv": ("raw_orders",
        "8df58ef3d2d7e9944010f7beecd9b75367f5588ec6e3c91cec19ae3345ef9ecf"),
    "olist_customers_dataset.csv": ("raw_customers",
        "c26c17f59f3027a6a0dbeb8f1fa373c38f3323ecc84f225a8f4820e5bb288df8"),
    "olist_order_items_dataset.csv": ("raw_order_items",
        "4f6abdbbc94036d0df4a76fa0520c072e31a40119d70f7f370fba1e2285d2bcb"),
    "olist_order_payments_dataset.csv": ("raw_order_payments",
        "61674868ed7b872aac3dcd95bf774448a88f6426b183f21be55f75af021ffdec"),
    "olist_order_reviews_dataset.csv": ("raw_order_reviews",
        "012b61c7593e34f51fa614efdf802b9c7056ce6aae5307ddb93236e7cfc797d7"),
    "olist_products_dataset.csv": ("raw_products",
        "3e6569628a17fbc75fd206ee357b59e20364b9afa90f5b6cd5b4d624c58aa9cc"),
    "product_category_name_translation.csv": ("raw_category_translation",
        "a81f0d1f27b27e7293f761bc79e3ce8f348ee39c4b3ed3e49bde38f478586278"),
}


def download() -> None:
    RAW.mkdir(parents=True, exist_ok=True)
    for name, (_, digest) in FILES.items():
        path = RAW / name
        if not path.exists():
            print(f"downloading {name}")
            urllib.request.urlretrieve(f"{BASE}/{name}", path)
        if hashlib.sha256(path.read_bytes()).hexdigest() != digest:
            raise SystemExit(f"Checksum mismatch for {path}; delete it and rerun.")


def named_queries(text: str) -> dict[str, str]:
    """Split a file on '-- name: x' markers."""
    parts = re.split(r"^-- name: (\w+)\s*$", text, flags=re.M)
    return dict(zip(parts[1::2], parts[2::2]))


def build() -> None:
    download()
    TABLES_DIR.mkdir(parents=True, exist_ok=True)
    DB.unlink(missing_ok=True)
    with duckdb.connect(str(DB)) as con:
        for name, (table, _) in FILES.items():
            con.read_csv(str(RAW / name), header=True, sample_size=-1).create(table)
        con.execute((ROOT / "sql" / "00_staging.sql").read_text())
        for path in sorted((ROOT / "sql").glob("0[1-9]_*.sql")):
            for query_name, sql in named_queries(path.read_text()).items():
                df = con.sql(sql).df()
                df.to_csv(TABLES_DIR / f"{query_name}.csv", index=False, float_format="%.6f")
                print(f"{path.name}: {query_name} ({len(df)} rows)")


if __name__ == "__main__":
    build()
