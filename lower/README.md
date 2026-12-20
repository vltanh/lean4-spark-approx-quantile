# When Spark quantile summaries retain almost every value

The probes run locally with the stock Spark distributions and synthetic data. The count in the paper is the number of retained sample tuples after compression. The work metric counts tuples read from the inputs of nonempty binary merges. It excludes local sorting, JVM overhead and timing.

## Reproduce the checks

Run from `lower/` with Python 3.10 or later.

```sh
python3 verify.py
```

The integer reference model uses a stable sort and opposite-range predicates, independently of Spark’s two-pointer implementation. It enumerates permutations and ordered binary shapes for six leaves of five keys, tests randomized inputs and compares the archived Spark releases. It recomputes sample counts and work for small deterministic cases and checks the probability bound. The expected output is in checks.txt.

## Run the Spark probes

The scripts use Bash, Java and the Scala compiler packaged with the Spark distribution. The recorded runs used OpenJDK 21.0.13. Set SPARK_HOME to the Spark installation root, or install PySpark in a fresh Python environment as below. The scripts compile into temporary directories. Each run writes CSV to standard output.

```sh
scratch="$HOME/.local/state/agent-scratch/spark-quantile"
mkdir -p "$scratch"
export TMPDIR="$scratch"
python3 -m venv "$scratch/spark-check-355"
source "$scratch/spark-check-355/bin/activate"
python3 -m pip install pyspark==3.5.5
unset SPARK_HOME
bash run.sh > rerun355.csv
diff -u spark355.csv rerun355.csv
bash tree.sh
deactivate

python3 -m venv "$scratch/spark-check-430"
source "$scratch/spark-check-430/bin/activate"
python3 -m pip install pyspark==4.3.0
bash run.sh > rerun430.csv
diff -u spark430.csv rerun430.csv
deactivate
```

MergeProbe.scala runs the actual classes in the Spark distributions. The first line of each archived CSV names the fields. Parameters P, b, m give the partition count, reciprocal of twice the relative error, and partition size multiplier. There are mb rows per partition. The random generator uses java.util.Random(20261219L) afresh for each case. The labels striped, separated and three denote cyclic allocation, disjoint contiguous ranges and the three-key construction. The two-level schedule first groups partitions by index modulo the square root of P and then folds them in increasing group order. The binary schedule recursively halves each range of partition indices.

TreeCheck.scala separately runs a real local Spark 3.5.5 RDD.treeAggregate and the public DataFrame approxQuantile API. Its RDD program applies the corresponding single-column insert and compress-then-merge rules so the root can be inspected. It omits the outer array and the null/NaN checks because the input has one finite column. It counts driver combines, including the initial empty state. The root bytes measure the output of the SQL digest serializer. Network payload size depends on the transport. Arrival order is variable. The archived run is in tree355.txt. Run bash tree.sh 64 for a smaller square. The Spark 4.3.0 public API uses a different SQL scheduling path.

## Regenerate the research note

```sh
python3 -m pip install reportlab==4.4.10
python3 note.py spark_quantile_merges.pdf
```

The generator defaults to the DejaVu font directory on Debian. Set DEJAVU_DIR if the TrueType files are elsewhere. The paper reports the archived observations. It does not automatically replace them with numbers from a new run.

## Versioned sources

The following are the inspected Apache Spark Git blob IDs. Clickable references to publications, issue reports and tagged source files are in the note.

| File | Spark tag | Git blob |
| --- | --- | --- |
| QuantileSummaries.scala | v3.5.5 | e0cd6139a945f8078d7d810e2a073205d9f604b4 |
| ApproximatePercentile.scala | v3.5.5 | 5b44c3fa31bc79f935ef88dff922f1c3c8069f49 |
| StatFunctions.scala | v3.5.5 | dae2b70af78a77cfc8da6f7457b59d5b1acfc7a8 |
| RDD.scala | v3.5.5 | b63e5999127d406174d642d04a28fa268739030e |
| QuantileSummaries.scala | v4.3.0 | 7b0e6ddd330dc714cde8bbba0ea1a248041a2f11 |
| ApproximatePercentile.scala | v4.3.0 | b9caae5467ce8f21f5fbd41f245481aea79e3c09 |
| StatFunctions.scala | v4.3.0 | e812af229524f0d06e52a36e21bba5e624c881a3 |
