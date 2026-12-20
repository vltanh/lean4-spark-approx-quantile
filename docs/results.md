# Results and proof guide

The [manuscript](paper/rankmerge_ams.pdf) asks how much of the input survives a Spark merge and how to bound rank error when summaries merge in any order. Spark stores a weight and uncertainty for each retained key. RankMerge weights keys by powers of two and charges a possible loss once per sorted batch.

[Spark](#spark-summary-size-and-work) · [Other Spark bounds](#other-spark-bounds-in-the-manuscript) · [RankMerge](#rankmerge-proofs) · [Costs](#general-schedules-and-costs-in-the-manuscript) · [Capacity criterion](#necessity-of-capacity-growth) · [Measurements](#measurements-and-finite-checks)

The references below use the manuscript's numbering and TeX labels. Lean names are relative to `SparkQuantile` for Spark and `SparkQuantile.RankMerge` for RankMerge. The [Challenge](../Palomar/Challenge.lean) lists the statements checked by Comparator. The [Solution](../Palomar/Solution.lean) connects them to the library.

## Spark summary size and work

Fix an integer $b\ge4$ and relative error $\varepsilon=1/(2b)$. At a node of mass $n$, Spark absorbs an unprotected left tuple into its right neighbor exactly when $g_\ell+g_r+\Delta_r<n/b$. The first tuple is protected. The [source model](../SparkQuantile/Defs.lean) flushes a sorted buffer into an empty summary at each leaf. It merges by comparing the heads of the lists, taking the right head on ties. A tuple gains $\lfloor n'/b\rfloor$ in uncertainty if the opposite list of mass $n'$ has emitted a tuple and still has one pending.

Take $P$ leaves, each containing $0$, then $m=b-2$ copies of $1$, then $2$. A node with $p$ leaves has threshold $p$. A middle tuple from a child of size $r$ gains $p-r$ in uncertainty, bringing it to $p-1$. At an internal node, the first high tuple has weight $1$ and uncertainty at least $p-2$. It cannot absorb even one middle tuple. The middle tuples then block absorption all the way to the low keys.

| [Manuscript result](paper/stock.tex) | Lean proof | Scope |
| --- | --- | --- |
| Theorem 3.1 (`survive`) | [Spark.layout, Spark.survival](../SparkQuantile/Spark.lean) | The middle run consists of $mp$ copies of $(1,1,p-1)$. The last high tuple at an internal node has weight $p-1$ and zero uncertainty. |
| Theorem 3.1 applied to the cursor merge | [Spark.combine_refines, Spark.refinement, Spark.counterexample](../SparkQuantile/Source.lean) | Restoring the protected minimum gives the exact output of the cursor algorithm on every ordered binary tree. Its length $S$ satisfies $mp+2\le S\le bp$. |
| Corollary 3.2 (`cost`) | [Tree.path](../SparkQuantile/Defs.lean), [Spark.size_le, Spark.tree_cost](../SparkQuantile/Work.lean) | If $L$ is the sum of leaf depths, total tuple reads lie in $[mL,bL]$. Perfect trees have $L=P\log_2 P$. |
| Corollaries 3.2 and 3.3 (`driver`) | [Spark.fold_leaves, Spark.driver_cost, Spark.sequential, Spark.depth_two](../SparkQuantile/Work.lean) | For $u+1$ arriving groups of $k$ leaves, twice the number of driver reads lies in $[mku(u+3),bku(u+3)]$. Group shapes and arrival order are arbitrary. |
| [Table 1](paper/rankmerge_ams.tex) (`est`) | [Spark.no_log_bound](../SparkQuantile/Work.lean) | Given natural $C,K$, some $k\ge\max(K,3)$ works for every $b\ge4$. Set $P=k^2$ and $c=C(1+\lfloor\log_2 P\rfloor)$. Sequential reads exceed $cbP$. For any grouping into $k$ trees of $k$ leaves, driver reads and final length each exceed $cbk$. |

Each nonempty merge reads the sum of its input lengths. The driver count starts after the groups arrive. Taking $k=1$ and $u=P-1$ in the group formula gives $\Theta(bP^2)$ reads. Taking $u=k-1$ and $P=k^2$ gives $\Theta(bP^{3/2})$ reads and $\Theta(bP)$ final length. The manuscript derives peak logical space from that length and the cost of intermediate lists. Its schedule analysis concerns `RDD.treeAggregate` in Spark 3.5.5 for $P=k^2$, $k\ge3$. Spark 4.3.0 uses SQL aggregation in the public DataFrame path.

Lean proves the finite inequalities on the tied input. The paper derives the general upper bounds from the fact that no merge increases the combined tuple count. The [distinct-key construction in Theorem 3.1](paper/stock.tex) uses $jP+i$ in partition $i$, $0\le j<b$, in increasing order. The [integer model](../lower/verify.py) checks this family on small trees. General flush schedules, binary64 rounding and the correspondence between Lean and the JVM implementation lie outside the proof.

## Other Spark bounds in the manuscript

The following results have paper proofs in [Sections 2 to 5](paper/stock.tex). Let $F$ count input observations below a cut and $G$ sum retained weights there. For a surviving tuple, $C=n/b-\Delta$ never decreases and $g\le\max(1,C)$. A sibling brackets $(u,v]$ if its minimum is at most $u$ and its maximum exceeds $v$. For survivors in that interval, a bracketing sibling of mass $t$ increases $C$ by the fractional part of $t/b$. After compression, adjacent tuples with $i\ge3$ in one-based indexing satisfy $g_{i-1}+g_i\ge C_i$.

| Result | Hypotheses and conclusion |
| --- | --- |
| Lemma 2.1 (`prefix`) | On a flushed list, $0\le F-G\le\lfloor n/b\rfloor$ at strict, inclusive and tie-refined cuts. Each retained occurrence has true rank between its cumulative weight and that weight plus $\Delta$. |
| Theorem 3.4 (`fat`) | Let each leaf have $s=tb$ rows for integer $t\ge1$, bracket the same interval and place $s-2$ rows inside it. Every $p$-leaf node has $S\ge(b-1-2/t)p$ for every local order and flush schedule. Setting $t=b=P=k^2$ gives $N=P^3$, sequential work $\Omega(P^3)$, depth-two driver work $\Omega(P^{5/2})$ and space $\Omega(P^2)$. |
| Theorem 4.1 (`finite`) | With $N=bP$ independent identically distributed continuous draws, $0<a<1/2$ and $d>0$, every tree simultaneously has $S\ge(1-2a-d-1/b)N$ with probability at least $1-2Pe^{-ab}-\exp(-Nd^2/(4a+d))$. The event depends only on the leaves. |
| Theorem 4.2 (`whp`) | For the same sampling model, fixed $b\ge50$ and a fixed perfect tree with $P=2^h$, the probability of $S\ge0.76N$ tends to one as $h$ tends to infinity. |
| Theorem 5.1 (`phase`) | For fixed integers $s\ge b$, a perfect tree with $2^h$ leaves of $s$ rows and $D_j^*=\sum_{i<j}\{2^i s/b\}$ has worst root size $\Theta(N/(1+D_h^*))$ and worst merge work $\Theta(N\sum_{j<h}(1+D_j^*)^{-1})$. Braces denote fractional part. |
| Proposition 5.2 (`foldextra`) | For fixed integers $s\ge b$ and leaves of $s$ rows with $f=\{s/b\}>0$, a sequential fold has $S\le 2+rs+2N/(rf)$ for $1\le r\le P$. Taking $r=\lceil\sqrt P\rceil$ gives $O(\sqrt P)$. |

For Theorem 4.1, $b=5000$, $P=256$, $a=0.004$ and $d=0.001$ give at least $99.08\%$ retention with failure probability below $1.056\cdot10^{-6}$. In Theorem 5.1, if the reduced denominator of $s/b$ is a power of two, the fractional parts eventually vanish. Size and work are then $\Theta(N)$ and $\Theta(N\log P)$. Otherwise $D_h^*$ grows linearly in $h$, giving $\Theta(N/\log P)$ and $\Theta(N\log\log P)$.

## RankMerge proofs

At accuracy $A\ge1$ set $B=\max(2,A)$. Each level $j$ holds keys of weight $2^j$. A duplicate of the last buffered key carries to the next level with zero charge. A full buffer sorts and promotes the upper member of each consecutive pair. The charge $D$ increases by $2^j$ if any pair differs. At most one pair can straddle a given prefix cut.

| [Manuscript result](paper/construction.tex) | Lean proof | Statement |
| --- | --- | --- |
| Capacity rule (`capacity`) | [front_capacity, band_start, band_capacity](../SparkQuantile/Schedule.lean) | $K_j=4B$ for $j<6$. For $L_r=4\cdot2^r$ and $2+L_r\le j<2+2L_r$, $K_j=2BL_r(r+1)(r+2)$. |
| Lemma 6.1 (`certificate`), batch | [halve_ok, Batch.sizes, Batch.subset, Batch.discrepancy](../SparkQuantile/Batch.lean) | Halving a sorted even batch retains input keys and loses at most the weight of one incoming key at each cut. |
| Lemma 6.1, trace | [Build.carry, Build.compact, Build.mass_eq, Build.support, Build.certificate](../SparkQuantile/RankMerge.lean) | Merges, permutations and promotions preserve mass and retain only observed keys. For every downward-closed Boolean predicate, $G\le F\le G+D$. A trace includes pending keys. |
| Charge bound (`sum`, `cert`) | [Stage.cross, Stage.step](../SparkQuantile/Schedule.lean), [Build.potential, Build.budget](../SparkQuantile/Budget.lean) | $BD\le2N$. A common denominator for the visited stages turns each decrement in the remaining reciprocal budget into an integer payment. |
| Weighted selection | [select_ok, Build.lookup_ok](../SparkQuantile/Selection.lean) | For $1\le k\le N$, the first key whose cumulative weight reaches $k$ occurs at some true rank in $[k,k+D]$. |
| Theorem 6.2 (`accurate`) | [target_bounds, target_accuracy, Extrema.ends, Build.accuracy](../SparkQuantile/Accuracy.lean) | For any $0<A\le B$, a trace with the true extrema gives an observed answer in the rank interval below. |
| Execution of pushes | [push_size, push_correct, extract_spec](../SparkQuantile/Push.lean), [step_fuel, step_correct, step_stable, run_correct](../SparkQuantile/Run.lean) | Each step decreases the accumulator length plus twice the pending length. Given a valid trace and an accumulator within bounds, the run empties the pending list, preserves the trace and keeps each accumulator load below capacity. |
| Updates and arbitrary merges | [valid_single, Valid.merge, Input.valid, Input.accuracy](../SparkQuantile/Sketch.lean) | A nonempty tree of singleton rows computes a valid summary with exact extrema and count. Merging a singleton implements insertion. Every rational probability in $[0,1]$ satisfies Theorem 6.2. |
| Theorem 7.1 (`space`) | [cap_le, sparse, mass_tail, Build.space](../SparkQuantile/Space.lean), [Input.space](../SparkQuantile/Sketch.lean) | Every computed summary satisfies the explicit representative bound below. Low levels use the capacity bound. Each key at or above the cutoff consumes at least $2^{H_0}$ mass. |

For $p=a/q$ with $0\le a\le q$ and $q>0$, the decoder takes $k=\max(0,\lceil pN-D/2\rceil)$. It returns the maximum for $p=1$, the minimum for the remaining cases with $k=0$, and the weighted selection otherwise. The returned value $v$ has some one-based rank $r$ satisfying both

$$
F(<v)<r\le F(\le v),\qquad
\lfloor(p-1/A)N\rfloor\le r\le\lceil(p+1/A)N\rceil.
$$

For tied values, one admissible occurrence suffices. For instance, at $A=2$ a full batch of keys $1,\ldots,8$ promotes $2,4,6,8$ with weight two and charges $D=1$. At $p=1/2$ the decoder takes $k=4$ and returns $4$. The algorithm needs no final length estimate. Different trees can produce different admissible values.

The cutoff in `spaceBound` is $H_0=1+\lfloor\log_2\max(1,N/B)\rfloor$. Lean uses natural division and takes `Nat.log2 0` to be zero. It proves

$$
S\le\min\{N,2B H_0^2(\lfloor\log_2 H_0\rfloor+2)^2+B\}.
$$

The paper uses $H=1+\lceil\log_2\max(1,N/B)\rceil$ and $M(N)=BH^2\log_2^2(2+H)$. The cutoffs differ by at most one. Lean counts stored representatives in a list model with natural keys and exact arithmetic. The [Scala sketch](../rankmerge/src/RankSketch.scala) uses mutable arrays, signed 64-bit keys and counts, and probabilities supplied as binary64 values.

## General schedules and costs in the manuscript

In [Sections 6 and 7](paper/construction.tex), the paper treats ordered comparison keys and real probabilities. Its general schedule has even $K_j\ge4$ fixed independently of the data, final size and tree. The formal proofs above specialize the error budget and query guarantee to the displayed RankMerge schedule.

| Result | Argument and scope |
| --- | --- |
| Lemma 6.1 and Theorem 6.2 | Each original unit of mass participates in at most one full compaction per level. This gives $D\le N\sum_j1/K_j$. The sum is $2/B$ for RankMerge. Any schedule with $\sum_j1/K_j\le2/A$ suffices for the midpoint query. |
| Corollary 6.3 (`comparison`) | For fixed $0<\varepsilon<1$, take $A=\lceil2/\varepsilon\rceil$. The weighted prefixes have error at most $\varepsilon N$, and weighted selection at integer target $1\le t\le N$ returns a key with an occurrence in $[t,t+\varepsilon N]$. The sublinear state is closed under arbitrary merges without foreknowledge of $N$. |
| Theorem 7.1 (`bound`) | For RankMerge, $S\le\sum_j\min(\lfloor N/2^j\rfloor,K_j-1)$. The paper bounds the storage of a state, including growing buffers, scratch space and level metadata, by $O(\min(N,M(N)))$ words. |
| Theorem 7.2 (`time`) | With reusable receiver storage and disjoint nonempty leaves, build and merge work is $O(N\log(2B)+W)$. Sum $W=\sum_v(S_v+(1+\log_2 n_v)^2)$ over incoming states of length $S_v$ and mass $n_v$. For fixed orientations, $O(N\log(2B)+P M(N))$ suffices even with a bounded number of serializations per edge. |
| Theorem 7.2 and Remark 7.3 | In memory a persistent sequential fold, a depth-two sequence of disjoint folds and any tree merging smaller mass into larger all cost $O(N\log(2B))$. In the last case each incoming visit at least doubles the mass containing a given observation. The Spark extension uses the designated left receiver. |
| Query and wire costs | For $Q\ge1$ probabilities, sorting occupied buffers and merging runs with a heap costs $O(S\log(2S)+Q\log(2Q)+\log(2N))$ time and $O(S+Q+\log(2N))$ temporary words. With $L$ allocated levels, RankMerge encodes $44+4L+8S$ bytes. The stock SQL digest encodes $24+24S$ bytes for its own tuple count $S$. |

For a real zero-based target $pN$, Corollary 6.3 takes $A=\lceil4/\varepsilon\rceil$. If $\varepsilon N\ge2$, the rounding error plus $D$ fits in the allowance. Otherwise $D=0$ and the nearest feasible integer rank can be selected exactly. An admissible interval must contain a feasible rank.

The [comparison with earlier work](paper/related.tex) gives a separate argument using dyadic blocks. Assigning fractional errors $\varepsilon/(j(j+1))$ at levels $j\ge1$ gives $O(\varepsilon^{-1}\log^3(2N))$ space. Concatenating witness segments at each carry and listing final blocks in decreasing size realizes the state by streaming a permutation. With $B'=\lceil1/\varepsilon\rceil$, exact base blocks and weights $1/(2^r(r+1)(r+2))$ for $2^r\le j<2^{r+1}$ give the order of $M(N)$ with $B'$ in place of $B$. The [priority addendum](priority/README.md) explains the relation to Bagchi, Chaudhary, Eppstein and Goodrich. The separate question about merging the Greenwald–Khanna summary remains open in this analysis.

There is a limitation to using a single capacity forever. The [fixed-parity example](priority/rankmerge_priority.pdf) starts with $m$ keys per leaf and keeps the even positions of the sorted union at each parent. To leave $k$ keys below a cut at a parent, give its children $k$ and $\min(m,k+1)$ such keys. Starting at zero for the root of a height-$h$ perfect tree, the raw fraction below the cut is $\mathbb E[\min(X,m)]/m$ with $X\sim\mathrm{Binomial}(h,1/2)$. It approaches one at fixed $m$, even though the final sample has none below the cut. The [finite checks](priority/checks.txt) include $m=4$, $h=8$, with $884$ of $1{,}024$ raw keys below the cut. This example assumes fixed parity and fixed capacity.

## Necessity of capacity growth

[Section 8](paper/limits.tex) assumes fixed $A>2$, exact unbounded counters, even capacities $K_j\ge4$, exact equal carries and promotion of the upper partner. A decoder sees only the level sequences, $N$, $D$, the extrema and $p$. It must return an observed key. The [finite examples](../scripts/capacity.py) exercise these paper arguments.

| Result | Statement and proof idea |
| --- | --- |
| Proposition 8.1 (`exact`) | The midpoint decoder works at all sizes exactly when $\sum_j1/K_j\le2/A$. If a partial sum is too large, distinct inputs of suitable divisible lengths force enough charges to return the minimum at an inadmissible probability. |
| Lemma 8.2 (`same`) | For nondecreasing capacities and each $J\ge0$, arbitrarily large pairs of inputs have identical states but differ in the value of $d$ intermediate observations, where $d/(N-1)=1-\prod_{j=0}^J(1-1/K_j)$. An auxiliary equal-key leaf delivers the hidden value directly to a level before compaction. |
| Corollary 8.3 (`any`) | With nondecreasing capacities, validity of any such decoder forces $\prod_j(1-1/K_j)\ge1-2/A$ and $\sum_j1/K_j\le-\ln(1-2/A)$. A larger hidden fraction would force different answers from the same state. |
| Theorem 8.4 (`criterion`) | For nondecreasing $f\ge1$ on $[1,\infty)$ with $f(2x)\le C f(x)$, there exists a nondecreasing schedule with a valid decoder achieving worst-case $O(AH^2 f(H))$ space for all input sizes exactly when $\sum_{r\ge0}1/f(2^r)$ converges. |

For example, with $K_0=K_1=K_2=4$, the [paired inputs](../scripts/capacity.txt) have $N=65$ and $d=37$. The states agree on both extrema, retained keys, count and charge. The hidden copies all have value $-1$ in one input and $-2$ in the other.

For sufficiency in Theorem 8.4, an upper bound $W$ on the series gives capacities $2\max(2,\lceil AW h f(h)/2\rceil)$ on $h\le j+1<2h$ for dyadic $h$. Conversely, filling prescribed levels with distinct representatives bounds the sum of capacities in each block. Cauchy–Schwarz then bounds the reciprocal sum from below. The criterion excludes constant and logarithmic $f(H)$, while every $\log^{1+\eta}(2+H)$ with $\eta>0$ suffices. Filling a whole RankMerge block to one below capacity attains $\Theta(M(N))$ along a subsequence at fixed accuracy. Adaptive capacities, extra metadata and different pair rules fall outside this argument.

## Measurements and finite checks

The [experimental setup](paper/experiments.tex) uses local synthetic workloads. [Trial records](../rankmerge/results/) and the [summary CSV](../rankmerge/results/summary.csv) give timings, rank checks and sizes. The SQL ratios divide the stock median by the RankMerge median before rounding. Timings cover complete actions on cached data.

| [Table 3](paper/sqlrows.tex) (`sqltab`) | Rows | Partitions | Accuracy | Spark 3.5.5 | Spark 4.3.0 |
| --- | ---: | ---: | ---: | ---: | ---: |
| R, uniform | 320,000 | 64 | 10,000 | 5.50 | 4.62 |
| G, equal groups | 640,000 | 16 | 10,000 | 3.75 | 2.51 |
| U, uneven groups | 510,073 | 37 | 10,000 | 2.30 | 1.31 |
| L, low accuracy | 320,000 | 4 | 100 | 0.79 | 1.43 |

On Spark 3.5.5 in case L, median latency rose from 198.5 to 251.3 ms and the timing ranges overlap. Both implementations passed the recorded SQL rank checks.

| Evidence | Reading the results |
| --- | --- |
| [Table 2](paper/proberows.tex) (`probe`), [3.5.5](../lower/spark355.csv) and [4.3.0](../lower/spark430.csv) | On the same integers from 0 to 51,199, a fold retained 49,174 tuples with cyclic placement and 70 with contiguous ranges. Balancing the cyclic tree reduced reads from 25,208,761 to 499,170 and retained 49,166 tuples. |
| [RDD run](../lower/tree355.txt) | For $P=256$ and $b=5000$, Spark 3.5.5 retained 1,279,583 cyclic tuples. The public API and the instrumented run both returned the median 639,871. Arrival order can affect length. |
| [Table 4](paper/jvmrows.tex) (`jvm`) and [Table 5](paper/sizerows.tex) (`size`) | The direct JVM measurements time build, merge and query. For balanced uniform case 1 on 4.3.0, the medians were 2,375.45 and 263.95 ms. Encoded roots took 30,710,760 and 160,072 bytes. Stock used fewer root bytes on disjoint ranges in case 7 and on a single low-accuracy leaf in case 11. |
| [Table 6](paper/experiments.tex) (`profile`), [capacity calculations](../scripts/profiles.csv) | For distinct keys at $A=10{,}000$, RankMerge retains 139,999 entries at $N=1{,}279{,}999$ and 20,000 one row later. At $N=10^9$ the horizon-tuned, quadratic and RankMerge policies retain 415,000, 1,405,000 and 680,000 entries respectively. These are computed sizes. |

The [distinct-key recurrence](../scripts/profiles.py) (`counts`) starts at $t_0=N$. Each level receives $t_j$ entries and compacts $q_j=\lfloor t_j/K_j\rfloor$ batches. Thus $t_{j+1}=q_j K_j/2$, $S=\sum_j(t_j-q_j K_j)$ and $D=\sum_j2^j q_j$ on every tree. Equal carries can change this calculation on repeated keys.

[Validation](../rankmerge/test/Validate.scala) exercises prefixes, tied ranks, serialization, large counts and overflow. The [reproduction guide](verification.md) separates archived checks from JVM tests. Encoded root lengths measure neither network traffic nor peak heap. The [open questions](paper/related.tex) concern optimal deterministic space without a horizon, a matching sequential bound in Proposition 5.2 and memory use for many small groups under spilling and network transfer.
