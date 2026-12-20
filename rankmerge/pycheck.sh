#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export SPARK_LOCAL_IP=127.0.0.1
export PYSPARK_SUBMIT_ARGS='--driver-memory 690m --conf spark.driver.extraJavaOptions=-XX:ActiveProcessorCount=3 pyspark-shell'
export PYTHONPATH="$PWD:${PYTHONPATH:-}"
export PYTHONDONTWRITEBYTECODE=1
file="$PWD/test/python_check.py"
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
cd "$temp"
python3 "$file" "$@"
