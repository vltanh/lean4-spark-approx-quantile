# Spark approximate quantiles and RankMerge in Lean 4

[![Lean Action CI](https://github.com/formal-audit/lean4-spark-approx-quantile/actions/workflows/lean.yml/badge.svg?branch=main)](https://github.com/formal-audit/lean4-spark-approx-quantile/actions/workflows/lean.yml?query=branch%3Amain)

How much does balancing a merge tree save when Spark computes a percentile? On the same 51,200 integers distributed cyclically across 1,024 partitions, balancing cut total reads from 25,208,761 to 499,170. The root still held 49,166 tuples.

![Spark merge orders. The fold, two-level reduction and balanced tree all retain about 49,000 tuples, while total reads vary by a factor of about 50.](docs/figures/merge-cost.svg)

*The [stock probes](lower/README.md) give the same counts on Spark 3.5.5 and 4.3.0. The plot counts reads over the whole tree. The driver bounds below exclude work performed inside incoming groups.*

[Manuscript (PDF)](docs/paper/rankmerge_ams.pdf) · [Source](docs/paper/) · [Results and proof guide](docs/results.md) · [Prior work](docs/prior-work.md) · [RankMerge for Spark](rankmerge/README.md)

## Definitions

Give each partition a zero, $b-2$ ones and a two. Set $b\ge4$ and $\varepsilon=1/(2b)$. In the [exact model](SparkQuantile/Defs.lean), **every binary merge tree** on $P$ partitions retains at least

$$
(b-2)P+2
$$

tuples. Each interior tuple survives with weight $1$ and uncertainty $P-1$. A nonempty merge reads each input tuple once. For the depth-two row, $P=k^2$ with $k\ge3$, and the driver folds $k$ summaries of $k$ partitions each.

| Driver schedule | Driver reads on this family | Final tuples |
| --- | ---: | ---: |
| Sequential fold | $\Theta(bP^2)$ | $\Theta(bP)$ |
| Depth two | $\Theta(bP^{3/2})$ | $\Theta(bP)$ |

RankMerge stores observed keys with weights $2^j$ at level $j$. For positive integer accuracy $A$, put $B=\max(2,A)$. The summary tracks an integer charge $D$. For any prefix, its raw count $F$ and retained weighted count $G$ satisfy

$$
0\le F-G\le D,\qquad BD\le 2N.
$$

Every rational query $p\in[0,1]$ on a nonempty input returns an observed key with an occurrence of one-based rank $r$ satisfying

$$
\lfloor(p-1/A)N\rfloor\le r\le\lceil(p+1/A)N\rceil.
$$

## Results

The [Challenge](Palomar/Challenge.lean) states the comparison targets in the namespace `SparkQuantileChallenge`. The [Solution](Palomar/Solution.lean) proves them from the [library](SparkQuantile.lean).

| Compared declarations | What Lean proves |
| --- | --- |
| `refinement`, `counterexample` | A sorted leaf flush and a [two-cursor merge](SparkQuantile/Source.lean) give the [surviving triples](SparkQuantile/Spark.lean) and root size bounds on the tied input. |
| `tree_cost`, `driver_cost` | [Total reads](SparkQuantile/Work.lean) lie between $b-2$ and $b$ times the sum of leaf depths. The driver bound allows arbitrary shapes inside equal-size groups. |
| `sequential`, `depth_two`, `no_log_bound` | The finite inequalities give the displayed costs. One square partition count beyond any cutoff defeats the proposed logarithmic estimates for every $b\ge4$. |
| `front_capacity`, `band_capacity` | The [capacity schedule](SparkQuantile/Schedule.lean) depends only on accuracy and level. |
| `mass_eq`, `support`, `certificate`, `budget` | [Promotion traces](SparkQuantile/RankMerge.lean) preserve mass and retain observed keys. The [integer budget](SparkQuantile/Budget.lean) bounds all prefix deficits at once. |
| `lookup_ok`, `accuracy` | [Weighted selection](SparkQuantile/Selection.lean) at rank $k$ finds an occurrence in $[k,k+D]$. The [query](SparkQuantile/Accuracy.lean) handles ties and endpoints. |
| `run_correct`, `valid` | [Cascading pushes](SparkQuantile/Run.lean) finish with empty queues. Every [computed sketch](SparkQuantile/Sketch.lean) respects its capacities and records the correct count and extrema. |
| `space` | The [retained-key bound](SparkQuantile/Space.lean) is at most $N$ and polylogarithmic in $N$ at fixed accuracy. |

Lean uses natural keys, exact counts, one sorted flush per Spark leaf and a nonempty tree of singleton rows for RankMerge. The proof covers the executable reference algorithms. Finite JVM comparisons test their correspondence with Scala.

| Further results | Evidence |
| --- | --- |
| Distinct cyclic inputs, growing partitions, continuous draws and nonintegral compression thresholds | [Manuscript proofs](docs/results.md#other-spark-bounds-in-the-manuscript) |
| General error schedules, comparison summaries, processing time and wire size | [Manuscript analysis](docs/results.md#general-schedules-and-costs-in-the-manuscript) |
| Indistinguishable inputs and a necessary and sufficient growth criterion for fixed nondecreasing capacities | [Capacity converse](docs/results.md#necessity-of-capacity-growth) |
| Stock probes, SQL and direct JVM timings, root sizes and analytic capacity comparisons | [Measurements and finite checks](docs/results.md#measurements-and-finite-checks) |

## Proof outline

When a merge joins subtrees of sizes $p$ and $q$, an interior tuple from the left gains $q$ in uncertainty. The compression threshold also increases by $q$. The first high tuple blocks the reverse sweep at the boundary of the middle run. Each middle tuple then blocks its predecessor. Summing the surviving lengths over the internal nodes gives the work bounds.

RankMerge sorts a full buffer and promotes the upper partner of each adjacent pair. At most one pair crosses a given cut. A whole batch therefore costs at most one incoming weight in rank error. Equal pairs can carry without error. The Lean proof uses an integer potential to pay for these charges. For $0<p<1$, selecting at $\lceil pN-D/2\rceil$ centers the possible rank interval. A nonpositive target selects the minimum.

## Prior work

[Kiis](https://www.mail-archive.com/issues%40spark.apache.org/msg394868.html) reported poor compression and suspected quadratic growth. The counterexample tests the [sequential driver estimate](https://arxiv.org/html/2511.12025v2#S4.SS5.SSS2) and the [depth-two estimates](https://arxiv.org/html/2609.06982v1#S6.T5) on their respective schedules. Spark 3.5.5 uses the latter schedule for its RDD path. The Spark 4.3.0 DataFrame path uses SQL aggregation.

[Bagchi et al.](https://doi.org/10.1145/1240233.1240239) provide a route to deterministic merging without a known final size. Their canonical blocks with a summable error allocation yield the same asymptotic space order by the [argument in the addendum](docs/priority/rankmerge_priority.pdf). Priority for the general existence result is uncertain. The specific question of merging Greenwald–Khanna summaries within their sequential space bound remains separate. [Literature and formal precedents](docs/prior-work.md)

## Verification

The [toolchain](lean-toolchain) pins Lean 4.37.1. The project uses the standard library. Run from the repository root on Linux with Python 3 and bubblewrap.

```sh
lake build
lake env lean scripts/Audit.lean
python3 scripts/check_sync.py
lake env lake comparator --config=Palomar/comparator.json
bash scripts/verify.sh
```

[Verification guide](docs/verification.md) · [Comparator configuration](Palomar/comparator.json) · [Palomar metadata](Palomar/formalization.yaml)

## Layout

```text
SparkQuantile/  executable models, invariants and proofs
Palomar/        Challenge, Solution, Comparator configuration and metadata
docs/           manuscript, result map, literature, addendum and verification
scripts/        proof audit, finite checks, table generation and JVM comparison
lower/          Spark probes and independent integer model
rankmerge/      Scala extension, Python wrapper, tests and archived measurements
```

## Credits and license

The-Anh Vu-Le maintains the repository. [Credits](docs/CREDITS.md) · [Apache-2.0](LICENSE)
