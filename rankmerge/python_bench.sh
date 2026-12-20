#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
output=${1:-new_results}
mkdir -p "$output"
ver=$(python3 -c 'import pyspark;print(pyspark.__version__.replace(".",""))')
tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT
./pycheck.sh --bench > "$tmp"
grep -E '^(PASS|GROUPS)' "$tmp" > "$output/py$ver.txt"
sed -n '/^spark,kind/,$p' "$tmp" > "$output/uneven$ver.csv"
test $(wc -l < "$output/uneven$ver.csv") -eq 11
cat "$output/py$ver.txt"
