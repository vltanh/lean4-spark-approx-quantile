# Verification

Run the commands from the repository root. The [toolchain](../lean-toolchain) selects Lean 4.37.1 and the [manifest](../lake-manifest.json) has no external packages. Local verification needs Elan, Bash, Python 3.10 or newer, GNU coreutils and Linux with bubblewrap and unprivileged user namespaces.

## Lean and Comparator

```sh
bash scripts/lean.sh
```

| Step | What to inspect |
| --- | --- |
| `lake build` | Build [SparkQuantile](../SparkQuantile.lean) and the Palomar modules. The [Challenge](../Palomar/Challenge.lean) deliberately uses `sorry` at theorem targets. The [Solution](../Palomar/Solution.lean) supplies the proofs. |
| `lake env lean scripts/Audit.lean` | Check every library and Solution declaration, including private helpers, for transitive dependencies outside `propext`, `Classical.choice` and `Quot.sound`. Run examples for retention, reads, capacities, duplicate carries and endpoint queries. |
| `python3 scripts/check_sync.py` | Check the [shared definitions](../SparkQuantile/Defs.lean), statement signatures, Comparator targets, metadata alignment, audit imports and manuscript result labels. |
| `lake env lake comparator --config=Palomar/comparator.json` | Run the repository configuration under Lean and NanoDa. The shell script instead generates a local configuration in `.lake/` that requests con-ron as well. The registry selects its own external kernels. |

The Challenge imports only `Std`. Its definition block from `@[expose]` through `end SparkQuantile` matches the library block verbatim. When editing a definition, keep both blocks in the same order. Comparator checks that the named statements have the same meaning in the independent environments. The [result guide](results.md) describes the mathematical scope and the differences between the manuscript and the executable models.

## Finite checks and archived measurements

```sh
bash scripts/verify.sh
```

The [script](../scripts/verify.sh) uses only shell utilities and the Python standard library. It works in a fresh directory under `~/.local/state/agent-scratch/spark-quantile/`. It verifies the [JAR checksums](../rankmerge/SHA256SUMS) and recomputes the following evidence.

| Input | Check |
| --- | --- |
| [Independent integer model](../lower/verify.py) | Ordered merge trees, repeated flushes, stock probes and the finite probability bound. |
| [Canonical blocks](priority/verify.py) | Replay under a permutation, prefix checks and a fixed-parity counterexample. |
| [Capacity obstruction](../scripts/capacity.py) | The hidden-key construction yields indistinguishable summary states. |
| [Capacity profiles](../scripts/profiles.py) | The distinct-key recurrence reproduces the [archived occupancies](../scripts/profiles.csv) and the manuscript's profile table. |
| [Trials](../rankmerge/results/) | [Summaries](../rankmerge/summarize.py), [table rows](../scripts/tables.py) and [the plot](../scripts/figure.py) agree with the archive. SQL ratios use medians from raw nanoseconds before rounding. |

The timings describe local runs on a shared host. Recomputing the tables checks their arithmetic. Repeating the measurements on a different host can give different timings.

## JVM comparisons

Use a compatible JDK and a Spark distribution with its Scala compiler. Run the following for each matching distribution, with `SPARK_HOME` pointing to the directory containing `jars/`.

```sh
lake build
bash scripts/cross.sh
```

The [Lean program](../scripts/Cross.lean) and [Scala probe](../scripts/Cross.scala) independently emit the full Spark root triples and tuple reads, then RankMerge sizes, charges, weighted prefix counts and query answers. The script compares their output byte for byte. The cases include folds, balanced trees, distinct keys and ties. Finite agreement gives a regression test. It cannot establish a general refinement theorem for the JVM.

| Spark | Scala | Archive |
| --- | --- | --- |
| 3.5.5 | 2.12 | [Extension](../rankmerge/dist/rankmerge-spark-catalyst_2.12-3.5.5.jar) · [Probe data](../lower/spark355.csv) |
| 4.3.0 | 2.13 | [Extension](../rankmerge/dist/rankmerge-spark-catalyst_2.13-4.3.0.jar) · [Probe data](../lower/spark430.csv) |

See the [stock probe guide](../lower/README.md) for Spark's unmodified classes and the [extension guide](../rankmerge/README.md) for Scala validation, SQL workloads and PySpark. Use a fresh working copy for JVM builds and new measurements. JAR checksums apply to the distributed archives. ZIP compression can vary even for identical class files.

## Manuscript

```sh
bash scripts/paper.sh
```

The script runs pdfLaTeX on [the AMS source](paper/rankmerge_ams.tex) and writes `.lake/paper/rankmerge_ams.pdf`. It checks for unresolved references, undefined citations, duplicate labels and overfull boxes. The TeX distribution needs amsart, amssymb, geometry, booktabs, microtype and hyperref. The [bibliography](paper/refs.tex) and generated table rows are included.

## Palomar

| Field | Value |
| --- | --- |
| Repository | [formal-audit/lean4-spark-approx-quantile](https://github.com/formal-audit/lean4-spark-approx-quantile) |
| Project root | `.` |
| Comparator configuration | [Palomar/comparator.json](../Palomar/comparator.json) |
| Metadata | [Palomar/formalization.yaml](../Palomar/formalization.yaml) |
| Statement module | `Palomar.Challenge` |
| Proof module | `Palomar.Solution` |
| License | [Apache-2.0](../LICENSE) |

The [manual preflight](../.github/workflows/palomar-preflight.yml) runs the [pinned verifier](https://github.com/PalomarRegistry/PalomarSubmission/tree/c18d9ea8e9c24a9e334bc0e6c0900b241162ea92) in full mode for the selected public commit. The [registry policy](https://github.com/PalomarRegistry/PalomarPolicy/blob/main/CONTRIBUTING.md) applies to that exact commit. A local Comparator run covers only part of hosted verification.
