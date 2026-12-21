"""
sales_data_validation.py
------------------------
Lightweight data-quality validation for salon-channel sales extracts,
intended to run before loading data into the silver/gold layers of an
Azure Data Lake Gen2 + Synapse pipeline (e.g. locally, in Azure Data
Factory custom activity, or in a Synapse Spark / notebook job).

IMPORTANT -- case-study sample code:
* This script uses a GENERIC, illustrative schema only. It contains no
  client data and makes no claim about any real production dataset.
* Adapt REQUIRED_COLUMNS and the checks to your own source schema.

Usage:
    python sales_data_validation.py path/to/sales_orders.csv

Exit code is 0 when no blocking issues are found, 1 otherwise, so the
script can gate a pipeline step.
"""

import sys

import pandas as pd

# Generic gold-layer schema expected from the sales extract.
REQUIRED_COLUMNS = [
    "order_id",
    "order_date",
    "salon_id",
    "product_id",
    "quantity",
    "net_amount",
]

# Columns that must never be empty on a valid order line.
NON_NULL_COLUMNS = ["order_id", "order_date", "salon_id", "product_id"]

# Numeric columns that must not contain negative values.
# (Returns/credit notes, if your business has them, should be modelled
# explicitly -- e.g. with a transaction_type flag -- not hidden as
# negative sales.)
NON_NEGATIVE_COLUMNS = ["quantity", "net_amount"]


def validate_sales_data(df: pd.DataFrame) -> list[str]:
    """Run all checks and return a list of human-readable issue messages."""
    issues: list[str] = []

    # 1) Required columns -------------------------------------------------
    missing = [col for col in REQUIRED_COLUMNS if col not in df.columns]
    if missing:
        issues.append(f"Missing required columns: {missing}")
        # Further checks would fail without these columns, so stop here.
        return issues

    # 2) Duplicate order lines -------------------------------------------
    # One row per order line: the same order + product should appear once.
    duplicate_mask = df.duplicated(subset=["order_id", "product_id"], keep=False)
    if duplicate_mask.any():
        issues.append(
            f"Duplicate order lines (same order_id + product_id): "
            f"{int(duplicate_mask.sum())} rows"
        )

    # 3) Null values in key columns --------------------------------------
    for col in NON_NULL_COLUMNS:
        null_count = int(df[col].isna().sum())
        if null_count:
            issues.append(f"Null values in '{col}': {null_count} rows")

    # 4) Negative amounts / quantities -----------------------------------
    for col in NON_NEGATIVE_COLUMNS:
        numeric = pd.to_numeric(df[col], errors="coerce")
        non_numeric = int(numeric.isna().sum() - df[col].isna().sum())
        if non_numeric:
            issues.append(f"Non-numeric values in '{col}': {non_numeric} rows")
        negative_count = int((numeric < 0).sum())
        if negative_count:
            issues.append(f"Negative values in '{col}': {negative_count} rows")

    # 5) Date parsing ------------------------------------------------------
    parsed_dates = pd.to_datetime(df["order_date"], errors="coerce")
    unparseable = int(parsed_dates.isna().sum() - df["order_date"].isna().sum())
    if unparseable:
        issues.append(f"Unparseable order_date values: {unparseable} rows")
    if parsed_dates.notna().any():
        future_count = int((parsed_dates > pd.Timestamp.today().normalize()).sum())
        if future_count:
            issues.append(f"order_date values in the future: {future_count} rows")

    return issues


def print_summary(df: pd.DataFrame, issues: list[str]) -> None:
    """Print a short validation summary for logs / pipeline output."""
    print("=" * 60)
    print("Sales data validation summary")
    print("=" * 60)
    print(f"Rows checked          : {len(df):,}")
    if "order_id" in df.columns:
        print(f"Distinct orders       : {df['order_id'].nunique():,}")
    if "salon_id" in df.columns:
        print(f"Distinct salons       : {df['salon_id'].nunique():,}")
    if "order_date" in df.columns:
        dates = pd.to_datetime(df["order_date"], errors="coerce")
        if dates.notna().any():
            print(f"Order date range      : {dates.min().date()} to {dates.max().date()}")
    if "net_amount" in df.columns:
        total = pd.to_numeric(df["net_amount"], errors="coerce").sum()
        print(f"Total net_amount      : {total:,.2f}")
    print("-" * 60)
    if issues:
        print(f"FAILED with {len(issues)} issue(s):")
        for issue in issues:
            print(f"  - {issue}")
    else:
        print("PASSED: no data-quality issues found.")
    print("=" * 60)


def main(argv: list[str]) -> int:
    if len(argv) != 2:
        print("Usage: python sales_data_validation.py <sales_orders.csv>")
        return 2

    df = pd.read_csv(argv[1])
    issues = validate_sales_data(df)
    print_summary(df, issues)
    return 1 if issues else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
