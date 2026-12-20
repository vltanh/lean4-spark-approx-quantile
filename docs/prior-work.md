# Prior work on Spark quantiles and deterministic merging

The Spark result concerns the cost of a particular merge procedure. The RankMerge result concerns a deterministic error guarantee under repeated merging. The history of each question matters. Spark users reported ineffective compression before the cost analyses appeared. Deterministic buffer reduction and summable error budgets also predate RankMerge.

[Result map](results.md) · [Manuscript bibliography](paper/refs.tex) · [Priority addendum](priority/rankmerge_priority.pdf)

## Spark's merge rule and the cost estimates

The [Spark API](https://spark.apache.org/docs/4.3.0/api/java/org/apache/spark/sql/DataFrameStatFunctions.html) calls its parameter `relativeError`. Its interval has additive rank tolerance $\varepsilon N$ around $pN$, with integer rounding. This distinction matters for rare values and long runs of ties. [SPARK-29336](https://github.com/apache/spark/pull/26029) addressed merge accuracy. The [implementation](https://github.com/apache/spark/commit/de360e96d776f51c0fd7c31dcec142feabf3d543) adds uncertainty to a tuple bracketed by the other child. That increment can also prevent compression.

| Source | Evidence | Scope of the comparison |
| --- | --- | --- |
| [SPARK-46706](https://issues.apache.org/jira/browse/SPARK-46706) and [Kiis, SPARK-47836](https://www.mail-archive.com/issues%40spark.apache.org/msg394868.html) | Reports of slow percentile aggregation. In April 2024 Kiis identified poor compression and suggested quadratic growth with partition count. The [benchmark](https://github.com/tanelk/spark/commit/3b16f429a77b10003572295f42361fbfb2f3c63e) varies the partitioning. | A measured slowdown motivates a worst-case construction. The same wall-clock symptom can have other causes. |
| [Spark PR 52701](https://github.com/apache/spark/pull/52701) | Proposed using a DataSketches doubles sketch for approximate percentiles. The PR closed without merging. | Changing the sketch to improve performance is an existing idea. The error contract must be checked separately. |
| [Cao, Saloni and Harrison, v2, §IV-E2, equation (7)](https://arxiv.org/html/2511.12025v2#S4.SS5.SSS2) | For a sequential driver fold they give $\Theta((P/\varepsilon)\log(\varepsilon N))$ time. See also the [IEEE BigData proceedings](https://doi.org/10.1109/BigData66926.2025.11401044). | The equation number and fold description refer to the preprint. The comparison concerns sketch construction before exact selection. |
| [Harrison and Cao, TreeRedux v1, §VI-B and Table V](https://arxiv.org/html/2609.06982v1#S6.T5) | The Spark GK Sketch row gives $O((\sqrt P/\varepsilon)\log(\varepsilon N))$ time and $O((\sqrt P/\varepsilon)\log(\varepsilon N/\sqrt P))$ memory. Note c discusses work on the sketch separately. | The depth-two driver receives group summaries. Work inside a group is excluded. The result leaves the proposed executor-side finalization operation untouched. |

For $N=bP$ and $\varepsilon=1/(2b)$ the sequential estimate becomes $\Theta(bP\log P)$, while the depth-two estimates are $O(b\sqrt P\log P)$. On the tied family the driver reads $\Theta(bP^2)$ or $\Theta(bP^{3/2})$ tuples respectively. The root alone requires $\Theta(bP)$ entries. [The Lean witness](../SparkQuantile/Work.lean) chooses a square $P$ beyond an arbitrary cutoff and defeats all these estimates on that same input. [Theorem 3.4](paper/stock.tex) treats growing leaf sizes with $\varepsilon N/P$ tending to infinity on paper.

### Which Spark operations are covered?

| Operation | Versioned source | Relation to the formal model |
| --- | --- | --- |
| Sorted flush, merge and reverse sweep | [3.5.5](https://github.com/apache/spark/blob/v3.5.5/sql/catalyst/src/main/scala/org/apache/spark/sql/catalyst/util/QuantileSummaries.scala#L153-L228) and [4.3.0](https://github.com/apache/spark/blob/v4.3.0/sql/catalyst/src/main/scala/org/apache/spark/sql/catalyst/util/QuantileSummaries.scala#L154-L229) | Both versions take the right tuple first on equal finite keys. The [model](../SparkQuantile/Defs.lean) takes one sorted flush into an empty summary, uses exact counts and applies the strict absorption test. |
| Public DataFrame query | [3.5.5 StatFunctions](https://github.com/apache/spark/blob/v3.5.5/sql/core/src/main/scala/org/apache/spark/sql/execution/stat/StatFunctions.scala#L63-L100), [RDD.treeAggregate](https://github.com/apache/spark/blob/v3.5.5/core/src/main/scala/org/apache/spark/rdd/RDD.scala#L1238-L1289), [4.3.0 StatFunctions](https://github.com/apache/spark/blob/v4.3.0/sql/core/src/main/scala/org/apache/spark/sql/execution/stat/StatFunctions.scala) | The default depth in 3.5.5 groups $P=k^2$ partitions by residue modulo $k$ for $k\ge3$. The 4.3.0 path uses SQL aggregation. The proof accepts arbitrary inner tree shapes of the given group size. |
| SQL digest | [3.5.5 ApproximatePercentile](https://github.com/apache/spark/blob/v3.5.5/sql/catalyst/src/main/scala/org/apache/spark/sql/catalyst/expressions/aggregate/ApproximatePercentile.scala) and [4.3.0](https://github.com/apache/spark/blob/v4.3.0/sql/catalyst/src/main/scala/org/apache/spark/sql/catalyst/expressions/aggregate/ApproximatePercentile.scala) | The probes count tuples and serialized bytes. The Lean bound counts tuples. JVM allocation, binary64 arithmetic and actual transport costs remain separate. |

## What mergeability requires

Under [Agarwal et al., §1.1](https://madalgo.au.dk/fileadmin/madalgo/OA_PDF_s/J102.pdf), a multiset can have different valid summaries. Merging any compatible pair must yield a valid summary for the union under the same error guarantee, with size controlled by the combined mass. This admits different answers from different trees. Section 3.2 separates the question for the Greenwald–Khanna representation from a broader conjecture that deterministic mergeable quantiles in the comparison model require linear space. [Nelson, §2.3.2](https://www.sketchingbigdata.org/fall20/lec/notes.pdf#page=27) spells out the importance of an unknown final length.

RankMerge addresses the general question. It compares keys, retains observed representatives, and chooses capacities from the requested accuracy and the level alone. At $A=\lceil 2/\varepsilon\rceil$, the charge bound gives $D\le\varepsilon N$. Thus the same state answers every prefix query to that tolerance and yields an observed key within the allowance of each feasible integer target rank. The [finite inequalities](results.md#rankmerge-proofs) are machine checked for natural keys. The arbitrary ordered-key and asymptotic arguments are in [Corollary 6.3 and Theorem 7.1](paper/construction.tex).

### Deterministic constructions

| Precedent | What carries over | What still needs an argument |
| --- | --- | --- |
| [Munro and Paterson, 1980](https://doi.org/10.1016/0304-3975(80)90061-4), [Manku, Rajagopalan and Lindsay, 1998](https://www.cs.umd.edu/~samir/498/manku.pdf) | Limited-storage selection and one-pass buffer reduction. The 1998 COLLAPSE operation alternates offsets when the output weight is even. | RankMerge always promotes the larger partner. The one-sided error bound uses the fact that at most one sorted pair straddles any given cut. The [1999 follow-up](https://research.ibm.com/publications/random-sampling-techniques-for-space-efficient-online-computation-of-order-statistics-of-large-datasets) uses sampling. |
| [Greenwald and Khanna, 2001](https://www.cis.upenn.edu/~sanjeev/papers/sigmod01_quantiles.pdf), [Cormode and Veselý, 2020](https://arxiv.org/abs/1905.03838) | The sequential deterministic comparison bound is $O(\varepsilon^{-1}\log(\varepsilon N))$ in the large-stream regime, with a matching lower bound. | Spark's merge changes uncertainty at interior tuples. A sequential bound for the GK algorithm does not bound the size produced by this merge rule. |
| [Greenwald and Khanna, 2004](https://cs.emory.edu/~cheung/Courses/584/Syllabus/papers/Quantiles/2004-Greenwald-PODS04.pdf), [Agarwal et al., §§3.1 and 3.2](https://doi.org/10.1145/2500128) | Distributed order statistics, one-way merging and rescaling with a known size. | An arbitrary binary tree may put summaries carrying prior error on both sides of every merge. A bound must hold throughout that tree. |
| [Bagchi, Chaudhary, Eppstein and Goodrich, §4](https://arxiv.org/pdf/cs/0307027#page=5), [journal publication](https://doi.org/10.1145/1240233.1240239) | Maximal canonical blocks and summable errors at successive levels give a deterministic stream construction without a length bound. | Keep the collection of blocks, specify a comparison-only reduction and prove closure when independently built collections meet. The deduction below yields the same space order as RankMerge. |
| [Zhang and Wang, SSDBM 2007](https://web.cs.ucla.edu/~weiwang/paper/SSDBM07_2.pdf) | A growing sequence of substreams removes the need to know the final stream length. | Independently formed partial substreams need a rule for arbitrary repeated merging. Their [biased-quantile paper](https://doi.org/10.1145/1321440.1321601) concerns a different error objective. |
| [Karnin, Lang and Liberty, Table 1](https://arxiv.org/pdf/1603.05346#page=6), [Karnin and Liberty, Appendix A, Theorem 11](https://proceedings.mlr.press/v99/karnin19a/karnin19a.pdf#page=15) | The former lists deterministic MRL as mergeable. The latter states a deterministic fully mergeable coreset result for low discrepancy. | The common compactor size in the threshold calculation depends on $N$. A shared horizon suffices for that calculation. Independently initialized states with unrelated horizons require further justification. |
| [Assadi et al., 2023](https://doi.org/10.4230/LIPIcs.ICDT.2023.19), [Gribelyuk et al., 2024](https://www.cs.princeton.edu/~hy2/files/GKfinal.pdf) | Weighted inputs and symmetric sequential summaries refine the deterministic streaming picture. | Exact weights describe mass. A partial summary can carry rank error in addition to that mass. RankMerge records the error separately. |

### How the earlier block construction gives arbitrary merging

For a deterministic reduction of equal-mass children, retain a block for each occupied binary digit of the stream length. When collections merge, combine equal-size blocks by binary carries. Each block has a witness segment of original keys. Concatenating the child segments witnesses each carry. List the final segments in decreasing size. Each starts at a multiple of its own length, and the remaining suffix is shorter. Streaming that permutation reconstructs the same maximal blocks. The merge needs only the stored summaries.

The [priority addendum](priority/rankmerge_priority.pdf) specializes this idea to ordered keys. With $B'=\lceil1/\varepsilon\rceil$, use exact base blocks of power-of-two size at least $B'$ and less than $2B'$. For $2^r\le j<2^{r+1}$ assign

$$
w_j=\frac{1}{2^r(r+1)(r+2)}.
$$

The sum over bands telescopes to one. Round $B'/w_j$ up to a power of two. If the combined sorted lists exceed this capacity, keep even positions at double weight. The fractional deficit added at level $j$ is at most $w_j/(2B')$. Summing the capacities to height $H$ costs $O(B'H^2\log^2(2+H))$ words. The replay and this choice of weights are deductions from the canonical-block framework. They explain why neither existence nor that space order alone establishes priority. [Section 10](paper/related.tex) gives the calculation, and [the finite checks](priority/verify.py) compare merges with replay.

RankMerge instead stores partially filled levels indexed by absolute weight, carries adjacent equal keys at zero charge and uses a midpoint decoder. The [space criterion](results.md#necessity-of-capacity-growth) depends on these operations and on which fields the decoder can inspect. It gives no lower bound for all deterministic mergeable summaries. Whether the GK representation itself admits full merging within its sequential space bound remains separate.

## Alternative guarantees and models

| Family | Distinction |
| --- | --- |
| [KLL](https://arxiv.org/abs/1603.05346) and [randomized mergeable summaries](https://doi.org/10.1145/2500128) | Random compaction can reduce space. The error analysis includes a failure probability. |
| [q-digest](https://courses.csail.mit.edu/6.885/spring06/papers/ShrivastavaBAS.pdf) and [Gupta, Singhal and Wu, §6](https://arxiv.org/pdf/2404.03847#page=30) | A bounded universe permits operations on key encodings. The latter paper discusses partial mergeability. |
| [Relative rank](https://arxiv.org/abs/2004.01668), [elastic compactors](https://arxiv.org/abs/2411.01384), [adaptive compactors](https://arxiv.org/abs/2511.17396) and [Domes and Veselý, §§1.2 and 1.5](https://arxiv.org/pdf/2610.18347#page=4) | Relative rank error scales with the rank of a query. The assumptions on stream size in the deterministic variants matter when passing from streaming to arbitrary merging. |
| [DDSketch](https://arxiv.org/abs/1908.10693) | Relative value error can give a very different rank error near a large atom or a gap. |
| [SplineSketch, §6 and Appendix B.2](https://arxiv.org/pdf/2504.01206v3#page=24) | Numerical interpolation yields a different rank estimator. Separate instances by dyadic size give a related reduction to balanced merges at extra space cost. |
| [Fernando, Bindra and Daudjee, EDBT 2023](https://openproceedings.org/2023/conf/edbt/paper-9.pdf) | Empirical sketch comparisons depend on input and workload. The [local measurements](results.md#measurements-and-finite-checks) compare Spark and RankMerge only. |

## Related formalizations

| Public Lean source | What the declarations cover |
| --- | --- |
| [Linear Compactor Sketch](https://github.com/google-deepmind/formal-papers-2023/blob/07aeb63067d9f2b6e2e31b0f56f66747f4ec7bfc/arxiv/2304.07652/Papers/arxiv_2304_07652/MainTheorem.lean) and [compactor merge](https://github.com/google-deepmind/formal-papers-2023/blob/07aeb63067d9f2b6e2e31b0f56f66747f4ec7bfc/arxiv/2304.07652/Papers/arxiv_2304_07652/LinearCompactorMerge.lean) | A randomized single-query guarantee and addition of piecewise linear rank functions for disjoint endpoint sets. See the [interpolation paper](https://arxiv.org/abs/2304.07652). |
| [Quantile space lower bound](https://github.com/google-deepmind/formal-papers-2024/blob/ddfd8d4fc6153b3db68d4d48a269a10cba85e6a3/arxiv/2406.12149/Papers/arxiv_2406_12149/Implications.lean) | A lower bound in bits for finite-alphabet deterministic streaming, via [approximate counting](https://arxiv.org/abs/2406.12149). |
| [RelSketch](https://github.com/KyleClouthier/bitrep/blob/632a36bc724ef9d371fe94d0e1daddcd507b613b/proofs/RelSketchMerge.lean) | Associativity, commutativity and identity for adding bucket counts. RankMerge can return different valid states on different trees. |
| [Rust GK benchmark specification](https://github.com/lfglabs-dev/rust-formal-verification-benchmark/blob/97add2989d7f4338c585a621485f663c9352cfb9/Benchmark/Cases/Quantiles/GreenwaldKhanna/Specs.lean) | A specification comparing linear and logarithmic insertion positions. The Spark retention question concerns compression after merging. |

These are independent comparisons. The [Lean library](../SparkQuantile.lean) depends only on the pinned Lean distribution.

## Search scope

The search through December 20, 2026 covered arXiv full text and version histories, conference and journal records, cited papers and lecture notes, Apache Spark tags, issue discussions and pull requests, public GitHub sources, indexed Lean Zulip discussions and the [Palomar catalogue](https://data.palomar-registry.org/api/v1/results?q=quantile). Search terms paired `QuantileSummaries` with `quadratic`, `compression`, `driver`, `treeAggregate` and `retention`. Searches for `deterministic mergeable quantiles`, `unknown stream length`, `comparison model`, `canonical sets`, `discrepancy`, `capacity schedule`, `RankMerge` and `Greenwald Khanna` covered proposed constructions, lower bounds and formal precedents.

No matching public proof of the simultaneous Spark retention construction or the fixed-capacity criterion surfaced. The search found no Lean development with the same Spark and RankMerge conclusions. Unpublished work, unindexed repositories and differently phrased results limit what these searches can establish. The [addendum](priority/README.md) records related formulations and their hypotheses.
