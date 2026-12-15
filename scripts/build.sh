#!/usr/bin/env bash
# Builds the DuckDB warehouse from scratch (bronze -> silver -> gold) and
# exports the gold layer to data/gold/*.csv for the Power BI model.
#
# Usage: ./scripts/build.sh            (needs the DuckDB CLI on PATH)
set -euo pipefail
cd "$(dirname "$0")/.."

DB="build/warehouse.duckdb"
mkdir -p build data/gold reports
rm -f "$DB" "$DB.wal"

for step in sql/*.sql; do
    echo "==> $step"
    duckdb -bail "$DB" -f "$step"
done

echo "Build finished: $DB"
