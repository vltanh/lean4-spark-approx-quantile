#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
: "${SPARK_HOME:=$(python3 -c 'import os,pyspark;print(os.path.dirname(pyspark.__file__))')}"
classes=$(mktemp -d)
trap 'rm -rf "$classes"' EXIT
jars="$SPARK_HOME/jars/*"
java -Xmx480m -cp "$jars" scala.tools.nsc.Main -usejavacp -d "$classes" MergeProbe.scala
java -Xmx768m -XX:ActiveProcessorCount=3 -cp "$classes:$jars" MergeProbe
