# Priority and scope review

Review date — December 19, 2026. Section 10 of the manuscript and its bibliography give the mathematical comparison. This file records the search scope so another reader can try to falsify the assessment. It is a literature review, not a certification of priority or a patent search.

The [priority addendum](../priority/rankmerge_priority.pdf) expands the Bagchi et al. comparison with a proof of closure under arbitrary merging and a choice of weights recovering the same asymptotic space order. The revised manuscript incorporates both deductions. Priority for an explicit resolution of the general conjecture remains unverified.

## How the comparisons were made

We used web search, arXiv full-text search, references in primary sources, tagged Apache Spark source, public issue and pull request discussions, and targeted searches of indexed GitHub and Zenodo material. We screened for the following distinctions before comparing asymptotic formulas.

- Uniform additive rank error, with a deterministic guarantee on every stream. Relative value and relative rank error are separate objectives.
- Keys accessed by comparison, with counters and copies of observed keys. A bounded universe gives extra operations.
- A state may have more than one valid representation. An arbitrary binary tree of compatible states must yield another valid state of the same accuracy, with a bound in terms of the total number of observations. Bitwise associativity is a stronger restriction.
- A shared upper bound on the final mass can change an algorithm's capacity choices. An unknown-length streaming algorithm also needs a rule for combining independently formed partial states.
- A lower bound for a prescribed push rule, layout, and decoder may fail when those choices change.
- Driver work, whole-tree work, peak logical state, serialized root size, and end-to-end runtime are distinct quantities.

### Representative searches

These are reproducible search terms grouped by purpose. The engines may expand or omit individual terms. This is not a dump of every result.

| Question | Search phrases |
| --- | --- |
| Spark symptom or proof | `"QuantileSummaries" "quadratic" merge "Spark" slowdown tree retention counterexample proof`, `SPARK-47836`, `SPARK-46706`, `SPARK-29336`, `Spark 52701 DoublesSketch` |
| Published cost models | `Spark approximate quantile driver time memory treeAggregate Greenwald Khanna Cao Harrison`, `TreeRedux Spark GK Sketch` |
| Deterministic mergeability | `"quantiles" "deterministic" "mergeable" "conjecture" comparison quantile summary 2026 deterministic arbitrary merge space`, `"fully mergeable" deterministic quantile sketch without knowing n` |
| Unknown horizon and discrepancy | `"KLL" "deterministic" "compactors" quantiles increasing capacities unknown stream length deterministic summable error`, `geometric streams epsilon approximations Bagchi merge reduce summable weights`, `deterministic fully mergeable coreset discrepancy threshold` |
| Converse | `"quantile sketches" compactor "lower bound" deterministic variable capacities compaction buffer error mergeable`, `deterministic quantiles capacity schedule mergeable comparison lower bound` |
| Other public implementations and preprints | `"RankMerge" quantile`, `site:github.com deterministic mergeable quantile sketches`, `site:zenodo.org deterministic mergeable quantile summary` |

### Strongest competing evidence

1. [SPARK-47836](https://issues.apache.org/jira/browse/SPARK-47836) and the [benchmark commit](https://github.com/tanelk/spark/commit/3b16f429a77b10003572295f42361fbfb2f3c63e) predate this work. Kiis already implicated ineffective compression and suggested quadratic scaling. [PR 52701](https://github.com/apache/spark/pull/52701) proposed a different sketch. A broad discovery claim for the performance issue would be inaccurate.
2. [Cao, Saloni and Harrison, version 2](https://arxiv.org/abs/2511.12025v2), equation (7), and [Harrison and Cao, version 1](https://arxiv.org/abs/2609.06982v1), Table V and Section VI-B, give the two cost estimates tested. The latter text was consulted through an indexed [HTML mirror](https://rt.http3.lol/index.php?q=aHR0cHM6Ly9hcnhpdi5vcmcvaHRtbC8yNjA5LjA2OTgydjE). Table V, note c, announces follow-up work on the sketch. The scope and results of any such follow-up need separate examination when available. The schedules differ. The reference versions matter if either paper is revised. The theorem concerns Spark's source-level merge with a common tolerance.
3. [Agarwal et al.](https://users.cs.utah.edu/~jeffp/papers/merge-summ-TODS.pdf), Sections 1.1 and 3.2, and [Nelson](https://www.sketchingbigdata.org/fall20/lec/notes.pdf), Section 2.3.2, motivate the comparison-model question. Our result is relevant to the general prediction about linear space. It does not settle whether a specific GK summary can itself be merged within its sequential bound.
4. [Manku, Rajagopalan and Lindsay](https://research.ibm.com/publications/approximate-medians-and-other-quantiles-in-one-pass-and-with-limited-memory) provide the deterministic buffer ancestry. [Karnin, Lang and Liberty](https://arxiv.org/abs/1603.05346), Table 1, already describe a mergeable deterministic baseline. [Karnin and Liberty](https://proceedings.mlr.press/v99/karnin19a/karnin19a.pdf), Appendix A, Theorem 11, explicitly state a fully mergeable deterministic theorem. Their common buffer size in the displayed derivation depends on the final size parameter.
5. [Bagchi et al.](https://www.cse.iitd.ac.in/~bagchi/j_streaming.pdf), Section 4, already use a summable allocation to canonical levels without a known horizon. The paper here spells out a short adaptation to arbitrary binary merges for ordered sets of weighted points. This weakens any claim to priority for existence alone. [Zhang and Wang](https://web.cs.ucla.edu/~weiwang/paper/SSDBM07_2.pdf) also address streaming without an advance length.

## Finding

The most defensible contributions are the simultaneous Spark counterexample and its probabilistic and arithmetic refinements, and the explicit necessity and sufficiency theorem for the stated class of fixed capacities. The latter uses two inputs with the same state to handle arbitrary decoders. We found no earlier matching proof or exact combination of the RankMerge policies. We would describe the algorithm as a particular synthesis with an implementation and a converse theorem. Earlier papers already supply major ingredients. Neither the name nor a failure to find the exact formula establishes priority.

The search excludes private implementations and unpublished work. Coverage of repositories, non-English material and recent preprints can be incomplete. Before submission, check for new versions and compare any claimed precursor against the rules in Sections 6 and 8, including how equal values are handled and what the decoder sees.
