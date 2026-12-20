#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${SPARK_HOME:=$(python3 -c 'import os,pyspark;print(os.path.dirname(pyspark.__file__))')}"
export SPARK_HOME
version=$(basename "$(ls "$SPARK_HOME"/jars/spark-catalyst_*.jar | head -1)" .jar)
jar="$PWD/build/$version/tests.jar"
[[ -f "$jar" ]] || bash build.sh
case "$1" in
  check) java -XX:ActiveProcessorCount=2 -Xmx440m -cp "$jar:$SPARK_HOME/jars/*" rankmerge.Validate ;;
  bench) java -XX:ActiveProcessorCount=3 -Xms512m -Xmx1080m -XX:+UseSerialGC -cp "$jar:$SPARK_HOME/jars/*" rankmerge.Bench "${2:-5}" ;;
  sql) export SPARK_LOCAL_IP=127.0.0.1
       temp=$(mktemp -d)
       trap 'rm -rf "$temp"' EXIT
       cd "$temp"
       "$SPARK_HOME/bin/spark-submit" --master 'local[2]' --class rankmerge.SqlCheck --driver-memory 850m \
         --conf spark.ui.enabled=false --conf spark.sql.adaptive.enabled=false --conf spark.sql.shuffle.partitions=4 \
         --conf spark.sql.extensions=org.apache.spark.sql.rankmerge.RankMergeExtension \
         --conf spark.driver.extraJavaOptions="-XX:ActiveProcessorCount=3 -XX:+UseSerialGC" "$jar" "${2:-3}" ;;
  *) echo 'Usage: ./run.sh check|bench|sql [repetitions]' >&2; exit 2 ;;
esac
