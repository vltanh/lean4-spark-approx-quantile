# Priority for the quantile conjecture

This is a separate addendum to the RankMerge manuscript. The question is whether there is a deterministic, fully mergeable, sublinear-space quantile summary for comparison keys at fixed additive rank tolerance and without advance knowledge of the final size. The review is dated December 19, 2026. The annotated links on page 4 point to the underlying public texts.

## Reproduction

Run the following in a clean extraction with Python 3.10 or later. The finite checks require only the standard library.

```sh
python3 verify.py > rerun.txt
diff -u checks.txt rerun.txt
```

To regenerate the PDF, install reportlab 4.4.10 and the DejaVu fonts. Set DEJAVU_DIR if the four regular and bold Sans and Serif TrueType files are outside /usr/share/fonts/truetype/dejavu.

```sh
python3 -m pip install reportlab==4.4.10
python3 build.py
```

The finite checks concern the addendum's construction and the fixed-parity example, not Spark timing or the RankMerge code. The separate witness computation stores the full input so it can certify that merging summaries is equivalent to processing some permutation. The actual two_states operation has access only to summaries. The replay computation uses a one-pass binary counter independent of that operation. The example with 5 and 3 items can be verified by hand. The six-leaf tests exercise only block alignment. The larger cases exercise actual losses. They use singleton base blocks, so they check both summable error schedules but do not exercise the optional larger base block optimization. The proofs cover all sizes.

## Editorial implication

RankMerge gives a correct counterexample to the general linear-space prediction. A direct route through earlier work exists and does not need the RankMerge-specific operations. Do not present the general existence result, or even its space order by itself, as a verified first. A narrower claim about the explicit observation may be supportable if a wider citation audit continues to find no prior source. The Spark bounds and the necessity theorem for the restricted capacity family are separate questions.

## Scope of the search

The review compared early and published versions of Mergeable Summaries, checked the neighboring definitions and proof parameters, and searched proceedings, preprints (including arXiv full text), lecture notes, bibliographies, and web-indexed GitHub, Zenodo and OpenReview results. Representative searches included the following.

- “any deterministic mergeable quantile summary” and “deterministic mergeable” with “conjecture”, “comparison model”, “disproved” or “resolved”.
- “Does there exist a deterministic” with “quantiles sketch” and “mergeable”.
- “MRL”, “fully mergeable”, “deterministic” with “upper bound”, “unknown stream length”, “capacity” and “advance”.
- “merge-and-reduce”, “mergeable coreset”, “binary counter”, “canonical sets”, “deterministic sampling”, “summable error”, “unknown n” and “arbitrary merge tree”.
- Author and citation searches for Bagchi–Chaudhary–Eppstein–Goodrich, Agarwal et al., Greenwald–Khanna, Manku–Rajagopalan–Lindsay, Zhang–Wang, Karnin–Lang–Liberty, Karnin–Liberty, Jelani Nelson and Domes–Veselý.

Additional checks beyond the twelve linked items in the PDF include the following.

- [Luo et al.](https://dmac.rutgers.edu/~graham/pubs/papers/nquantvldbj.pdf), discussion preceding Section 4.2.5, describe q-digest as the deterministic mergeable candidate. Its universe restriction matters.
- [Phillips](https://arxiv.org/abs/1601.00617), the introductory section on computational models and primitives, uses a more restrictive same-size formulation in his discussion. The exact definition in the conjecture allows the output bound to scale with combined mass.
- [Cormode et al.](https://arxiv.org/abs/2004.01668), Appendix C, separate unknown-length merging from restarting a streaming sketch. Their construction is randomized.
- [Gupta, Singhal and Wu](https://arxiv.org/abs/2404.03847), Section 6, work in the bounded-universe model and discuss partial mergeability.
- [SplineSketch](https://arxiv.org/abs/2504.01206v3), Appendix B.2 and concluding discussion, distinguishes balanced merging from arbitrary merging. The sketch uses numerical interpolation.
- [Suri, Tóth and Zhou](https://doi.org/10.1007/s00454-006-1269-4), Sections 4 and 5, distinguish known lengths from sampling-based removal of this assumption.
- [The stream automaton result in Dagstuhl Seminar 08341](https://drops.dagstuhl.de/storage/16dagstuhl-seminar-proceedings/dsp-vol08341/DagSemProc.08341.4/DagSemProc.08341.4.pdf) uses general signed frequency-vector streams. It does not give a comparison-only transformation for the insertion-only quantile question.

This is a record of a targeted search. It does not represent exhaustive forward citation coverage or establish the absence of an earlier explicit proof.
