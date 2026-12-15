#!/usr/bin/env bash
# Runs every SQL test in tests/ against the warehouse built by build.sh.
#
# Convention: a test is a query that returns the rows breaking a rule.
# No rows = pass. Any row (or a SQL error) = fail.
#
# Usage: ./scripts/test.sh
set -uo pipefail
cd "$(dirname "$0")/.."

DB="build/warehouse.duckdb"
SUMMARY="${GITHUB_STEP_SUMMARY:-/dev/null}"
failed=0

echo "| Test | Result |" >> "$SUMMARY"
echo "|---|---|" >> "$SUMMARY"

for test in tests/*.sql; do
    name="$(basename "$test" .sql)"
    if ! output="$(duckdb -readonly -bail -csv "$DB" -f "$test" 2>&1)"; then
        echo "FAIL  $name (SQL error)"
        echo "$output" | sed 's/^/      /'
        echo "| $name | :x: SQL error |" >> "$SUMMARY"
        failed=$((failed + 1))
    elif [ -n "$output" ]; then
        rows=$(( $(printf '%s\n' "$output" | wc -l) - 1 ))
        echo "FAIL  $name ($rows row(s) break the rule)"
        printf '%s\n' "$output" | head -n 11 | sed 's/^/      /'
        echo "| $name | :x: $rows row(s) break the rule |" >> "$SUMMARY"
        failed=$((failed + 1))
    else
        echo "PASS  $name"
        echo "| $name | :white_check_mark: pass |" >> "$SUMMARY"
    fi
done

if [ "$failed" -gt 0 ]; then
    echo "$failed test(s) failed."
    exit 1
fi
echo "All tests passed."
