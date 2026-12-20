# Spark approximate quantiles and RankMerge

For each of `P` partitions, take a zero, `b − 2` ones and a two. At relative rank error `1/(2b)`, Spark's summary retains **at least (b − 2)P + 2 tuples on every binary merge tree** in the exact-arithmetic model. Each interior tuple gains just enough rank uncertainty to block compression. Changing the tree changes the work, yet all the ones survive.

[AMS manuscript](paper/rankmerge_ams.pdf) · [Lean proofs](SparkQuantile) · [RankMerge for Spark](rankmerge/README.md) · [Benchmark reproduction](REPRODUCE.md) · [Priority review](priority/rankmerge_priority.pdf)

## What the counterexample changes

For `b ≥ 4`, the following are worst-case bounds on the aligned family. Work counts input tuples read by nonempty driver merges. The depth-two row uses `P = k²` partitions grouped into `k` summaries of `k` partitions each, as in Spark 3.5.5's RDD path.

| Driver schedule | Work | Final summary |
| --- | --- | --- |
| Sequential fold | Θ(bP²) | Θ(bP) |
| Depth two | Θ(bP³ᐟ²) | Θ(bP) |

The counterexample concerns published cost estimates for Spark's merge procedure. Spark's rank guarantee and the classical sequential Greenwald–Khanna theorem are separate questions. Spark 4.3.0 uses a different public DataFrame aggregation path.

RankMerge uses sorted pair compaction, exact carries for duplicate keys and an integer error certificate. It needs no estimate of the final input size. The [Scala aggregate](rankmerge/src/RankPercentile.scala) is opt-in. In the archived local SQL comparisons it had a lower median time in seven of eight cases. See [the measurements](rankmerge/results) for the slower case and the [paper](paper/experiments.tex) for the experimental setup.

## Check the proofs

The library uses Lean 4.24.0 and its standard library. From the repository root, with Lean and Lake available, run

```sh
lake build
lake env lean Audit.lean
```

Alternatively, `bash audit/lean.sh` also checks that all reported dependencies are among Lean's standard axioms. [Audit.lean](Audit.lean) includes executable examples for both algorithms. The only external program used by the audit script beyond the Lean build and shell utilities is Python 3.

### Main theorems

Names below are relative to `SparkQuantile`. The Spark model uses `m = b − 2`. In a fold, `n` counts merges, so there are `n + 1` inputs.

| Statement | Entry point |
| --- | --- |
| A sorted-buffer flush and two-cursor merge agree with the three-key specialization for every tree. | [Spark.refinement](SparkQuantile/Source.lean) |
| Every middle record survives with unit weight and uncertainty `P − 1`. | [Spark.counterexample](SparkQuantile/Source.lean), [Spark.layout](SparkQuantile/Spark.lean) |
| Total reads lie between `m` and `m + 2` times the sum of leaf depths. Both driver schedules have explicit two-sided bounds. | [Spark.tree_cost, sequential, depth_two](SparkQuantile/Work.lean) |
| For every constant and cutoff there is a square partition count beyond the cutoff violating all three proposed logarithmic bounds together. | [Spark.no_log_bound](SparkQuantile/Work.lean) |
| Every allowed trace preserves mass and support. At every prefix the raw count minus the weighted count lies in `[0,D]`. | [RankMerge.Build.certificate](SparkQuantile/RankMerge.lean) |
| The implemented capacity schedule gives `B·D ≤ 2N`, with `B = max(2,A)`. | [Schedule](SparkQuantile/Schedule.lean), [RankMerge.Build.budget](SparkQuantile/Budget.lean) |
| Every push sequence terminates, including cascading carries. Computed summaries satisfy the trace and capacity invariants. | [RankMerge.run_correct](SparkQuantile/Run.lean), [RankMerge.Input.valid](SparkQuantile/Sketch.lean) |
| The returned key is observed. Some occurrence has rank in the [literal floor/ceiling interval](SparkQuantile/Accuracy.lean) for every rational probability in [0,1], including ties and endpoints. | [RankMerge.Input.accuracy](SparkQuantile/Sketch.lean) |
| Retained keys are bounded by the smaller of N and an explicit polylogarithmic expression at fixed accuracy. | [RankMerge.Input.space](SparkQuantile/Sketch.lean), [spaceBound](SparkQuantile/Space.lean) |

The executable Lean model uses natural-number keys, unbounded integer counts and exact rational query probabilities. It represents a nonempty input as a tree of singletons, with insertion expressed as a merge with a singleton. It scans lists to locate buffers. The timed Scala implementation uses arrays. The proof covers the reference algorithm. The JVM, floating-point encoding, scheduler and wire format have no machine-checked refinement proof here. The continuous-input analysis, general capacity converse and RankMerge runtime analysis remain pen-and-paper results.

## Compare Lean with Spark

After `lake build`, set `SPARK_HOME` to a matching distribution and run

```sh
bash audit/cross.sh
```

This compiles a [JVM probe](audit/Cross.scala) against Spark and the archived RankMerge JAR, then compares its output byte for byte with [Lean](audit/Cross.lean). It checks all root triples and merge reads in 18 Spark cases, plus size, charge, 252 weighted prefix counts and 17 query answers in each of 36 RankMerge cases. Run separately with Spark 3.5.5 / Scala 2.12 and Spark 4.3.0 / Scala 2.13.

For offline checks of the archived stock probes, timing tables and priority examples, run

```sh
bash audit/verify.sh
(cd priority && python3 verify.py | diff -u checks.txt -)
```

## Historical scope

The earlier framework of Bagchi, Chaudhary, Eppstein and Goodrich implies a deterministic, fully mergeable, sublinear comparison summary without knowing the final length. A choice of summable weights recovers the space order of RankMerge. We make no claim of being first to resolve the general conjecture of Agarwal et al. The separate question about the GK summary itself remains outside this result. See the [priority addendum](priority/README.md) and [literature audit](audit/NOVELTY.md).
