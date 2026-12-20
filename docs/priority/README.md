# Priority for the quantile conjecture

The [addendum](rankmerge_priority.pdf) accompanies the [RankMerge manuscript](../paper/rankmerge_ams.pdf). The question is whether there is a deterministic, fully mergeable, sublinear-space quantile summary for comparison keys at fixed additive rank tolerance and without advance knowledge of the final size. The review is dated December 19, 2026. The annotated links on page 4 point to the underlying public texts.

## Reproduction

Run from `docs/priority/` with Python 3.10 or later. The finite checks require only the standard library.

```sh
python3 verify.py | diff -u checks.txt -
```

To regenerate the PDF, install reportlab 4.4.10 and the DejaVu fonts. Set DEJAVU_DIR if the regular and bold Sans and Serif TrueType files are outside /usr/share/fonts/truetype/dejavu.

```sh
python3 -m pip install reportlab==4.4.10
python3 build.py
```

The [finite checks](verify.py) cover block alignment, compaction losses and the fixed-parity example. The merge operation `two_states` uses summaries alone. A separate witness records the input so that a one-pass binary counter can replay the same state on a permutation. The tests use singleton base blocks for both error schedules. Larger base blocks are treated in the proof.

## Relation to RankMerge

Canonical blocks with summable errors give a deterministic comparison summary without a known horizon. The [literature review](../prior-work.md) distinguishes the argument for general existence from the Spark lower bounds and the capacity criterion for RankMerge.

## Scope of the search

The review compared early and published versions of Mergeable Summaries, checked the neighboring definitions and proof parameters, and searched proceedings, preprints (including arXiv full text), lecture notes, bibliographies, and web-indexed GitHub, Zenodo and OpenReview results. Representative searches included the following.

- “any deterministic mergeable quantile summary” and “deterministic mergeable” with “conjecture”, “comparison model”, “disproved” or “resolved”.
- “Does there exist a deterministic” with “quantiles sketch” and “mergeable”.
- “MRL”, “fully mergeable”, “deterministic” with “upper bound”, “unknown stream length”, “capacity” and “advance”.
- “merge-and-reduce”, “mergeable coreset”, “binary counter”, “canonical sets”, “deterministic sampling”, “summable error”, “unknown n” and “arbitrary merge tree”.
- Author and citation searches for Bagchi–Chaudhary–Eppstein–Goodrich, Agarwal et al., Greenwald–Khanna, Manku–Rajagopalan–Lindsay, Zhang–Wang, Karnin–Lang–Liberty, Karnin–Liberty, Jelani Nelson and Domes–Veselý.

Related sources illustrate how the model affects the conclusion.

- [Luo et al.](https://dmac.rutgers.edu/~graham/pubs/papers/nquantvldbj.pdf), discussion preceding Section 4.2.5, describe q-digest as the deterministic mergeable candidate. Its universe restriction matters.
- [Phillips](https://arxiv.org/abs/1601.00617), the introductory section on computational models and primitives, uses a more restrictive same-size formulation in his discussion. The exact definition in the conjecture allows the output bound to scale with combined mass.
- [Cormode et al.](https://arxiv.org/abs/2004.01668), Appendix C, separate unknown-length merging from restarting a streaming sketch. Their construction is randomized.
- [Gupta, Singhal and Wu](https://arxiv.org/abs/2404.03847), Section 6, work in the bounded-universe model and discuss partial mergeability.
- [SplineSketch](https://arxiv.org/abs/2504.01206v3), Appendix B.2 and concluding discussion, distinguishes balanced merging from arbitrary merging. The sketch uses numerical interpolation.
- [Suri, Tóth and Zhou](https://doi.org/10.1007/s00454-006-1269-4), Sections 4 and 5, distinguish known lengths from sampling-based removal of this assumption.
- [The stream automaton result in Dagstuhl Seminar 08341](https://drops.dagstuhl.de/storage/16dagstuhl-seminar-proceedings/dsp-vol08341/DagSemProc.08341.4/DagSemProc.08341.4.pdf) uses general signed frequency-vector streams. It does not give a comparison-only transformation for the insertion-only quantile question.
