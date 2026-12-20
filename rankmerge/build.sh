#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${SPARK_HOME:=$(python3 -c 'import os,pyspark;print(os.path.dirname(pyspark.__file__))')}"
jars="$SPARK_HOME/jars/*"
version=$(basename "$(ls "$SPARK_HOME"/jars/spark-catalyst_*.jar | head -1)" .jar)
dest=build/"$version"
mkdir -p "$dest" dist
classes=$(mktemp -d)
trap 'rm -rf "$classes"' EXIT
java -XX:ActiveProcessorCount=3 -Xmx520m -cp "$jars" scala.tools.nsc.Main -usejavacp -deprecation -d "$classes" src/*.scala
python3 pack.py "$classes" "dist/rankmerge-$version.jar"
java -XX:ActiveProcessorCount=3 -Xmx520m -cp "$classes:$jars" scala.tools.nsc.Main -usejavacp -deprecation -d "$classes" test/*.scala
python3 pack.py "$classes" "$dest/tests.jar"
