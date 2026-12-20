"""Render the standalone priority note. Requires ReportLab and DejaVu fonts."""
from reportlab.pdfgen import canvas
from reportlab.lib.colors import HexColor
from reportlab.lib.styles import ParagraphStyle
from reportlab.platypus import Paragraph
from reportlab.pdfbase import pdfmetrics as pm
from reportlab.pdfbase.ttfonts import TTFont
from pathlib import Path
from os import environ
import os
os.chdir(Path(__file__).resolve().parent)
fontdir=Path(environ.get("DEJAVU_DIR","/usr/share/fonts/truetype/dejavu"))
for name,file in [('Body','DejaVuSerif'),('Bold','DejaVuSerif-Bold'),('Sans','DejaVuSans'),('Head','DejaVuSans-Bold')]:
    pm.registerFont(TTFont(name,str(fontdir/(file+'.ttf'))))
pm.registerFontFamily('Body',normal='Body',bold='Bold',italic='Body',boldItalic='Bold')
pm.registerFontFamily('Sans',normal='Sans',bold='Head',italic='Sans',boldItalic='Head')
navy,ink,muted,green,rule,pale=map(HexColor,['#152E45','#192F40','#475E71','#086757','#BFCFCD','#EDF5F2'])
c=canvas.Canvas('rankmerge_priority.pdf',pagesize=(612,792),invariant=1)
c.setTitle('Priority for the quantile conjecture')
c.setAuthor('RankMerge research note')
x=52
w=612-2*x
def line(y):
    c.setStrokeColor(rule)
    c.setLineWidth(.5)
    c.line(x,y,612-x,y)
def label(x,y,t,font='Head',size=9,col=green):
    c.setFont(font,size)
    c.setFillColor(col)
    c.drawString(x,y,t)
def block(t,y,width=w,indent=0,font='Body',size=10.7,leading=15.75,color=ink,draw=True):
    a=Paragraph(t,ParagraphStyle('txt',fontName=font,fontSize=size,leading=leading,textColor=color,spaceBefore=0,spaceAfter=0,splitLongWords=False))
    _,h=a.wrap(width,900)
    if draw:a.drawOn(c,x+indent,y-h)
    return h
def p(t,gap=9,**style):
    global y
    y-=block(t,y,**style)+gap
def h(t):
    global y
    y-=4
    p(t,5,font='Head',size=12.4,leading=16.5,color=green)
def banner(t):
    global y
    style=dict(width=w-26,indent=13,font='Sans',size=10.65,leading=15.6,color=navy)
    ht=block(t,y,draw=False,**style)
    c.setFillColor(pale)
    c.rect(x,y-ht-20,w,ht+20,stroke=0,fill=1)
    c.setFillColor(green)
    c.rect(x,y-ht-20,2.4,ht+20,stroke=0,fill=1)
    y-=10
    p(t,22,**style)
def new(n,heading,title):
    global y
    c.bookmarkPage('page'+str(n))
    c.addOutlineEntry(heading,'page'+str(n))
    label(x,752,'RANKMERGE     /     PRIORITY REVIEW',size=8.3)
    label(467,752,'19 DECEMBER 2026',size=8.1,col=muted)
    line(742)
    line(47)
    label(x,29,'DETERMINISTIC QUANTILE SUMMARIES',size=8,col=muted)
    label(527,29,f'{n}   /   4',size=8.3,col=muted)
    y=724
    p(title,13,font='Bold',size=21.6,leading=27.3,color=navy)
def end():
    print(c.getPageNumber(),round(y,1),'lower edge after spacing')
    assert y>=54, y
    c.showPage()
def row(name,desc):
    global y
    a=block(name,y,126,0,'Head',9.4,13.7,navy)
    b=block(desc,y,366,142,'Sans',9.75,13.7)
    y-=max(a,b)+5.4
    line(y)
    y-=5.4
new(1,'Assessment','Priority for the quantile conjecture')
banner('<b>The broad conjecture is false. Priority is uncertain.</b> The canonical blocks kept by Bagchi et al. in 2003 admit arbitrary repeated merges. Their paper gives the streaming construction. The proof on page 2 supplies the closure argument and a comparison-only specialization. The search found no earlier paper explicitly deriving this refutation from their work.')
h('The precise question')
p('Agarwal et al. [1–3] conjectured linear space for deterministic mergeable comparison quantiles. Any two valid states must yield a valid state for the multiset union at the same ε after arbitrary repeated merging. Size may depend on the current count. Keys are compared or copied. Final size and tree are unknown. States may vary with order [3].')
p('Different trees may give different admissible answers. Whether the specific Greenwald–Khanna summary is fully mergeable is a separate question that remains open.')
h('Why the literature appears inconsistent')
row('Bagchi et al.<br/>2003–04  [4, 5]','The retained summaries for maximal blocks already have the required structure. The final reduced output alone need not preserve it. A merge procedure for two whole states is implicit.')
row('MRL and KLL<br/>1998–99, 2016  [6, 7]','KLL lists deterministic MRL as mergeable. Its derivation sets a common capacity using n. MRL’s unknown-length follow-up uses random sampling. A shared bound changes the problem.')
row('Karnin and Liberty<br/>2019  [8]','Theorem 11 explicitly states deterministic full mergeability for low discrepancy, including thresholds. Its proof chooses one capacity from n. It gives no rule for unrelated horizons.')
row('Nelson<br/>2020  [9]','The notes identify precisely this issue for MRL and pose the sublinear comparison question as open. They cite Agarwal et al. directly.')
row('Domes and Veselý<br/>2026  [10]','Section 1.5 again credits MRL with full mergeability. Section 1.2 requires a polynomial size bound for the deterministic relative-error variant and discusses removing it for streaming.')
h('Recommended attribution')
p('The general conjecture fails as a consequence of earlier work. RankMerge provides an alternative construction, a Spark implementation and a converse for a specified class of capacity schedules. Priority for an explicit resolution remains unverified.',0)
end()

new(2,'Closure proof','Why the older streaming state merges')
p('Bagchi, Chaudhary, Eppstein and Goodrich [4, §4] partition a stream prefix into maximal aligned binary blocks. They keep the summary of each such block and spend a summable error budget across levels. The expanded proof [5, Theorem 4.1] specifies which state survives. The argument below isolates a consequence of that choice.')
h('Lemma 1. Closure under merging two states')
p('Suppose a block of size 2<super>j</super> has a summary computed from its two child summaries by a fixed deterministic rule depending only on j and those children. A singleton stores its key. Keep only the roots of the maximal blocks, one per nonzero binary digit of the prefix length. For a multiset, allow all states reachable under permutations of its elements.')
p('<b>Proof.</b> Take any two such states. Pair equal-size roots and apply exactly the original parent rule. With three equal-size roots, pair two in a fixed order and leave one. Continue upward until each size occurs at most once. This procedure uses only the stored summaries.')
p('To prove reachability, give each old root its hidden stream segment as a witness. Each new root has as witness the concatenation of its two child witnesses. List the surviving witnesses in strictly decreasing order of block size. The start of each block is divisible by its size because all preceding lengths are larger powers of two. The remaining suffix is shorter than that block. Hence these are exactly the maximal blocks for this order. Processing it reconstructs every root by the original rule. The order is a permutation of the union. Closure now holds by induction for every merge tree. The witnesses exist only in the proof. For instance, counts 5 and 3 give blocks of sizes 4, 1 and 2, 1. The singletons pair, then the two pairs combine, then the two fours give one eight.')
h('Proposition 2. A comparison-only instance')
p('Let 0 &lt; ε &lt; 1 and B = ⌈1/ε⌉. Use the inverse-square allocation from [4], conservatively normalized by ∑<sub>j≥1</sub> j<super>−2</super> ≤ 2. Put s<sub>0</sub> = 1. For j ≥ 1 let q<sub>j</sub> be the least power of two at least 2Bj<super>2</super>. A level-j block stores s<sub>j</sub> = min(2s<sub>j−1</sub>, q<sub>j</sub>) ordered representatives of equal weight 2<super>j</super>/s<sub>j</sub>.')
p('<b>Proof.</b> Merge the two sorted lists. Since the q<sub>j</sub> are nondecreasing powers of two and q<sub>j</sub> ≥ s<sub>j−1</sub>, either keep everything or keep even positions and double each retained weight. In the latter case s<sub>j</sub> = q<sub>j</sub>. At most one sorted pair can cross any cutoff. The fraction of mass lost below the cutoff is between zero and 1/(2q<sub>j</sub>) ≤ 1/(4Bj<super>2</super>). Child errors average because the represented masses match. Summing over levels gives a deficit of at most 1/(2B) ≤ ε/2. The same bound holds for a weighted union of roots.')
p('Each level costs O(Bj<super>2</super>) words for j ≥ 1, and only levels through ⌊log<sub>2</sub> n⌋ can occur. The total is O(ε<super>−1</super> log<super>3</super>(2n)), sublinear at fixed ε. All weights are integer powers of two at most n. The rule requires neither the eventual n nor arithmetic on key values. Lemma 1 proves arbitrary mergeability. Page 3 verifies the conversion to observed quantiles.',0)
end()

new(3,'Rank and capacity arguments','What the construction proves')
h('Returning a key with the required rank')
p('Write F for the actual prefix count and G for its weighted estimate in Proposition 2. At every strict and inclusive cut, 0 ≤ F − G ≤ D, where D = ⌊n/(2B)⌋. For a zero-based integer rank t in [0,n−1], select the first observed representative v at which G reaches t + 1. Then F(&lt;v) ≤ t + D and F(≤v) ≥ t + 1. Thus some occurrence of v has zero-based rank between t and t + D. This also handles repeated keys.')
p('For a real target φn, 0 &lt; φ &lt; 1, use t = ⌊φn⌋ if εn ≥ 1. The downward rounding costs less than one and the possible upper excess is at most D, so both sides meet the εn allowance. If εn &lt; 1, D = 0 and the weighted distribution is exact. Choose the nearest feasible integer rank. When no integer rank lies in the required real interval, even the full data cannot satisfy the literal request. The integer-target result has no such exception.')
h('The space order can also be recovered from the old framework')
p('Here is a further specialization, derived for this review. Use the error weights w<sub>j</sub> = 1/[2<super>r</super>(r+1)(r+2)] for 2<super>r</super> ≤ j &lt; 2<super>r+1</super>. Each band contributes 1/[(r+1)(r+2)], so the weights sum to one. Set q<sub>j</sub> to the least power of two at least B/w<sub>j</sub>. They are nondecreasing, and the extra deficit fraction is at most w<sub>j</sub>/(2B). The proof on page 2 applies unchanged.')
p('To express the dependence on ε, start with exact blocks of b keys, where b is the least power of two at least B. Keep fewer than b unmatched raw keys, merging them into a new block whenever b are available. Use s<sub>0</sub> = b. The replay proof appends any leftover raw keys last. For H = 1 + ⌈log<sub>2</sub> max(1,n/b)⌉, level j uses O(Bj log<super>2</super>(2+j)) words for j ≥ 1. Summing gives O(BH<super>2</super> log<super>2</super>(2+H)), the same asymptotic order as RankMerge. Paper [4] gives the summability rule. The weights and bound here are our deductions. They imply no equivalence of stored states or actual run times.')
h('Why a single fixed capacity cannot simply be reused forever')
p('Consider exact leaves of m keys. Each parent sorts two m-key samples and keeps even positions. Fix a cutoff. To force k low keys at a parent, require k and min(k+1,m) low keys at its children. Integer halving gives exactly k. Start with k = 0 at the root and recurse h times, assigning distinct keys below or above the cutoff at the leaves.')
p('A leaf with i right turns has min(i,m) low keys. The raw low fraction is E[min(X,m)]/m for X binomial with parameters h and 1/2. For fixed m, the probability of fewer than m right turns is bounded by a polynomial in h times 2<super>−h</super>. The low fraction tends to one, yet the root retains no low key. For m = 4 and h = 8 the fraction is 884/1,024. This example concerns the stated parity rule and weighted decoding. It does not challenge a construction with a correctly supplied size bound.',0)
end()

new(4,'Evidence and reproducibility','Sources and reproducibility')
p('Linked sources identify the results checked. The search covers public papers, arXiv full text, proceedings, lecture notes, references and indexed repository results as of December 19, 2026. Unindexed work or results phrased in other terminology may be missed.',10,size=10.3,leading=14.5)
def source(i,name,url,details):
    global y
    label(x,y-10,f'{i:02}',size=9.3)
    p('<a color="#086757" href="'+url+'"><b>'+name+'</b></a>  '+details,7,width=w-25,indent=25,font='Sans',size=9.55,leading=13.1)
source(1,'Agarwal et al. · earlier workshop manuscript','https://www-old.cs.utah.edu/~jeffp/papers/mergeSumm-MASSIVE11.pdf','Mergeable Summaries, introduction. The early version predicts impossibility for space polynomial in 1/ε and log n.')
source(2,'Agarwal et al. · PODS 2012','https://users.cs.utah.edu/~jeffp/papers/merge-summ.pdf','Mergeable Summaries, §3.2. The linear-space conjecture already appears here.')
source(3,'Agarwal et al. · ACM TODS 2013','https://users.cs.utah.edu/~jeffp/papers/merge-summ-TODS.pdf','Mergeable Summaries, §§1.1, 1.2, 3.1–3.2. Multiple valid states, comparison model, exclusion of a known n, two distinct conjectures, and binary carries for unequal inputs. DOI 10.1145/2500128.')
source(4,'Bagchi, Chaudhary, Eppstein and Goodrich · 2003','https://arxiv.org/abs/cs/0307027','Deterministic Sampling and Range Counting in Geometric Data Streams, §4. Canonical blocks and inverse powers with exponent greater than one.')
source(5,'Bagchi et al. · expanded version, 2004','https://www.cse.iitd.ac.in/~bagchi/j_streaming.pdf','§4, Figure 2 and Theorem 4.1. The maximal block summaries are retained for future insertions. The returned approximation is reduced separately.')
source(6,'Manku, Rajagopalan and Lindsay · SIGMOD 1999','https://archive.sigmod.org/publications/discs/2000.1/out/p_randomsamplingtgusrb.htm','Random Sampling Techniques for Space Efficient Online Computation of Order Statistics of Large Datasets. The abstract distinguishes the 1998 method from its randomized unknown-length extension.')
source(7,'Karnin, Lang and Liberty · FOCS 2016','https://arxiv.org/abs/1603.05346','Optimal Quantile Approximation in Streams, pp. 3 and 6. Compare the deterministic k choice with the MRL row of Table 1.')
source(8,'Karnin and Liberty · COLT 2019','https://proceedings.mlr.press/v99/karnin19a/karnin19a.pdf','Discrepancy, Coresets, and Sketches in Machine Learning, Appendix A, Theorem 11. The common capacity m scales as ε<super>−1</super> log(εn) for thresholds.')
source(9,'Jelani Nelson · 2020','https://www.sketchingbigdata.org/fall20/lec/notes.pdf','Sketching Algorithms, §2.3.2, pp. 27–28 and footnote 3. Explicitly poses the deterministic o(n) question after discussing incompatible choices of k.')
source(10,'Domes and Veselý · October 2026','https://arxiv.org/pdf/2610.18347','Almost Optimal Relative Error Streaming Quantiles with Full Mergeability, §§1.2 and 1.5. Compare their claims about the deterministic variants with [6–9].')
source(11,'Greenwald and Khanna · PODS 2004','https://cs.emory.edu/~cheung/Courses/584/Syllabus/papers/Quantiles/2004-Greenwald-PODS04.pdf','Power-Conserving Computation of Order-Statistics over Sensor Networks, §3.1.5. The pruning budget uses the global n.')
source(12,'Zhang and Wang · SSDBM 2007','https://web.cs.ucla.edu/~weiwang/paper/SSDBM07_2.pdf','A Fast Algorithm for Approximate Quantiles in High Speed Data Streams, §3.2. Growing substreams handle unknown length. The update rule does not merge two arbitrary partially filled substreams.')
h('Independent checks')
p('Run python3 verify.py in the supplement. All 30,240 ordered six-leaf trees reproduced their states on replay. Those inputs are small enough to be exact. Another 36 tests used 41 partitions, two schedules and up to 32,767 keys. Every case had a positive deficit somewhere, passed all cutoff checks and replayed exactly. The fixed-parity count was checked on 78 instances. These tests support the proofs. They cannot establish historical priority.',0,size=9.9,leading=13.6)
end()
c.save()
