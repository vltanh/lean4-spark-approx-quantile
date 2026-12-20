#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
: "${SPARK_HOME:=$(python3 -c 'import os,pyspark;print(os.path.dirname(pyspark.__file__))')}"
export SPARK_HOME
export SPARK_LOCAL_IP=127.0.0.1
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/classes"
java -Xmx450m -cp "$SPARK_HOME/jars/*" scala.tools.nsc.Main -usejavacp -d "$work/classes" TreeCheck.scala
cd "$work"
(cd classes && python3 -m zipfile -c ../tree.jar ./*.class)
"$SPARK_HOME/bin/spark-submit" --master 'local[2]' --class TreeCheck --driver-memory 768m --conf spark.ui.enabled=false --conf spark.driver.maxResultSize=512m --conf spark.driver.extraJavaOptions="-XX:ActiveProcessorCount=3 -XX:+UseSerialGC" tree.jar "$@"
