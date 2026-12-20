# RankMerge for Spark

An opt-in SQL aggregate for deterministic approximate percentiles. The distribution includes version-specific JVM extensions, a PySpark wrapper, Scala source, tests, timings and a [technical report](rankmerge_report.pdf). The SQL name is `rank_percentile`. It leaves the built-in functions unchanged. No external service is needed.

## Run it

Use the JAR matching the unmodified Apache Spark and Scala versions below. These builds use Spark Catalyst internals and are not promised to work on other releases or vendor engines. Test a new build in an isolated Spark session before deployment. For Spark 4.3.0 / Scala 2.13, from the extracted directory run

```sh
spark-sql --jars "$PWD/dist/rankmerge-spark-catalyst_2.13-4.3.0.jar" \
  --conf spark.sql.extensions=org.apache.spark.sql.rankmerge.RankMergeExtension \
  -e 'SELECT rank_percentile(id, array(0.5D,0.95D,0.99D), 10000) FROM range(1000000)'
```

For Spark 3.5.5 / Scala 2.12, use `dist/rankmerge-spark-catalyst_2.12-3.5.5.jar`. Use `--jars` to ship the JAR to executors. Supply the extension at session startup. If other extensions are configured, include the class in the comma-separated list.

```sql
SELECT product, rank_percentile(latency_ms, array(0.5D,0.95D,0.99D)) AS latency
FROM requests GROUP BY product
```

Use a single array of probabilities to share one state. An optional third integer argument sets accuracy A, default 10000. The rank tolerance is 1/A. Probabilities and accuracy must be foldable constants. SQL preserves the input type, ignores null rows, puts NaN above ordinary numbers, and returns null for an empty group or an empty probability array. Integers, floats, doubles, dates, timestamps, intervals and decimals of precision up to 18 have ordered 64-bit representations. Larger decimals are rejected. Casting them to double can collapse distinct values.

## PySpark

Start a new session. A pre-existing session may ignore the extension setting. Make the included rankmerge.py importable.

```python
from pathlib import Path
from pyspark.sql import SparkSession
from rankmerge import approx_quantile, percentile_approx
import pyspark

jar = next(Path("dist").resolve().glob("*-" + pyspark.__version__ + ".jar"))
spark = (SparkSession.builder.config("spark.jars", str(jar))
         .config("spark.sql.extensions",
                 "org.apache.spark.sql.rankmerge.RankMergeExtension")
         .getOrCreate())
df = spark.range(0, 1000000, 1, 64)
df.agg(percentile_approx("id", [0.5, 0.95, 0.99])).show()
print(approx_quantile(df, "id", [0.5, 0.95, 0.99], 0.0001))
```

The DataFrame-style helper follows Spark's double rank domain. It excludes NaNs and nulls, accepts a column name or list, and rounds the requested positive reciprocal up. Relative error zero or below 1/Int.MaxValue selects Int.MaxValue. This keeps all mass exact, since even the smallest lossy buffer then exceeds JVM array limits. Exact requests can exhaust memory. Probabilities are interpreted as their actual binary64 values and rank arithmetic uses exact decimals for those values. Rounding and valid choices inside a rank interval can differ from the built-in functions. Use the SQL form for integral columns beyond 2^53.

## Guarantees and limits

- For a nonempty input of N rows and any fixed binary merge tree of summaries with a common A, every output is an input value whose one-based rank interval intersects [floor((p−1/A)N), ceil((p+1/A)N)]. Equal values occupy a range of ranks. The endpoints return the actual minimum and maximum.
- The rank bound is deterministic. Changing partitioning or merge order can change the selected value. The tolerance applies to rank. The numeric distance between keys can be arbitrarily large.
- The state stores an exact observation count and an integer upper bound on cumulative rank deficit. It uses a private, versioned encoding. It cannot consume stock Spark states. Do not reuse a stateful streaming checkpoint from another aggregate. Internal bytes are designed for trusted Spark execution.
- Like Spark's array-backed operators, execution is subject to memory, 32-bit array and signed 64-bit count limits. A failed allocation or overflow is not a successful query. The tests cover local Spark execution. Many groups can still use substantial memory.
- The [measurement tables](../docs/results.md#measurements-and-finite-checks) show how the tradeoff depends on the input. Sparse partitions and high fan-in can favor RankMerge. Stock Spark can use less memory on few-partition workloads at lower accuracy. The report distinguishes serialized size from heap usage.

## Build and reproduce

Use a JDK or JVM compatible with the Spark distribution and Python 3.10+. The recorded runs used Linux and OpenJDK 21.0.13. The compiler comes from Spark's own scala-compiler JAR. No sbt installation is required. The build script packages the classes with Python’s zipfile. Use a fresh copy of `rankmerge/` to keep build outputs separate from the archived JARs. Run these steps once for each version, with a matching PySpark installation, e.g. in separate virtual environments.

```sh
export TMPDIR="$HOME/.local/state/agent-scratch/spark-quantile"
mkdir -p "$TMPDIR"
python3 -m pip install pyspark==4.3.0
export SPARK_HOME="$(python3 -c 'import pyspark, os; print(os.path.dirname(pyspark.__file__))')"
v=$(python3 -c 'import pyspark;print(pyspark.__version__.replace(".",""))')
mkdir -p new_results
bash build.sh
bash run.sh check > "new_results/check$v.txt"
bash run.sh bench 5 > "new_results/bench$v.csv"
bash run.sh sql 5 > "new_results/sql$v.csv"
bash python_bench.sh new_results
```

After running both versions, execute `python3 summarize.py new_results`. The included results directory contains the original five-trial data. To regenerate the report, install reportlab, provide DejaVu TrueType fonts in DEJAVU_DIR or the Debian default folder and run `python3 report.py`. The report uses the archived results.

## Files

| File | Purpose |
| --- | --- |
| src/RankSketch.scala | Mutable compactor, ranked queries, trusted state codec |
| src/RankPercentile.scala | Catalyst aggregate and extension registration |
| test/Validate.scala | Exhaustive binary streams, random trees, exact prefix/rank checks, count overflow |
| test/Bench.scala | JVM build, merge, query, serialization and rank comparisons |
| test/SqlCheck.scala | Spark execution plans, type checks, validation and cached SQL benchmarks |
| test/python_check.py | PySpark API tests and uneven-group SQL benchmark |
| results/summary.csv | Median and range of timings, state sizes and observed rank distances |
| results/bench*.csv | Direct JVM trials. The stock deficit column uses -1 for unavailable |
| results/sql*.csv, results/uneven*.csv | Complete SQL trials for the Scala and Python drivers |
| results/check*.txt, results/py*.txt | Validator outputs and skewed group sizes |
