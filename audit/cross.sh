#!/usr/bin/env bash
# Execute after lake build. SPARK_HOME points to one matching Spark distribution.
set -euo pipefail
cd "$(dirname "$0")/.."
: "${SPARK_HOME:=$(python3 -c 'import os,pyspark;print(os.path.dirname(pyspark.__file__))')}"
version=$(basename "$(ls "$SPARK_HOME"/jars/spark-catalyst_*.jar | head -1)" .jar)
jar="$PWD/rankmerge/dist/rankmerge-$version.jar"
test -f "$jar" || { echo "Missing $jar" >&2; exit 1; }
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cp="$jar:$SPARK_HOME/jars/*"
lake env lean --run audit/Cross.lean > "$work/lean.csv"
java -Xmx500m -XX:ActiveProcessorCount=3 -cp "$cp" scala.tools.nsc.Main -usejavacp -d "$work" audit/Cross.scala
java -Xmx650m -XX:ActiveProcessorCount=3 -cp "$work:$cp" Cross > "$work/jvm.csv"
test "$(wc -l < "$work/lean.csv")" = 54
diff -u "$work/lean.csv" "$work/jvm.csv"
echo "PASS $version. Matched 18 Spark roots and 36 RankMerge states."
