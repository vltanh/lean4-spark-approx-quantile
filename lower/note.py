"""Generate the research note with ReportLab and the DejaVu font family."""
from pathlib import Path
from reportlab.pdfgen import canvas
from reportlab.pdfbase import pdfmetrics as fm
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.lib.colors import HexColor
from reportlab.lib.styles import ParagraphStyle
from reportlab.platypus import Paragraph
import os, sys
fontdir=Path(os.getenv('DEJAVU_DIR','/usr/share/fonts/truetype/dejavu'))
for fam,fn in [('Body','DejaVuSerif'),('Sans','DejaVuSans')]:
    for k,suf in [('', ''),('B','-Bold'),('I', '-Italic' if fam=='Body' else '-Oblique')]:
        fm.registerFont(TTFont(fam+k,str(fontdir/(fn+suf+'.ttf'))))
    fm.registerFontFamily(fam,normal=fam,bold=fam+'B',italic=fam+'I',boldItalic=fam+'B')
navy='#142C43'; ink='#182F40'; teal='#006B65'; sky='#EAF5F3'; gray='#536777'; line='#C3D6D9'; white='#FFFFFF'
W,H=612,792
L=48
w=W-2*L
c=canvas.Canvas(sys.argv[1] if len(sys.argv)>1 else 'spark_quantile_merges.pdf',pagesize=(W,H),invariant=1)
c.setTitle('When Spark quantile summaries retain almost every value')
c.setAuthor('Research note • December 2026')
def txt(x,y,s,fn='Sans',sz=9,cl=navy,align='left'):
    c.setFont(fn,sz); c.setFillColor(HexColor(cl))
    {'left':c.drawString,'right':c.drawRightString,'center':c.drawCentredString}[align](x,y,s)
def rule(yy):
    c.setLineWidth(.65);c.setStrokeColor(HexColor(line));c.line(L,yy,W-L,yy)
def page(i,section,title):
    global y
    c.bookmarkPage(str(i)); c.addOutlineEntry(section.title(),str(i))
    txt(L,H-35,'DISTRIBUTED ALGORITHMS     /     RESEARCH NOTE', 'SansB',8.2,teal)
    txt(W-L,H-35,'19 DECEMBER 2026', 'Sans',8.1,gray,'right')
    rule(H-45)
    txt(L,H-70,f'{i:02d}    {section.upper()}', 'SansB',9,teal)
    y=H-100
    for t in title.split('|'):
        txt(L,y,t,'SansB',21,navy)
        assert fm.stringWidth(t,'SansB',21)<w,t
        y-=26
    y+=10
    rule(44)
    txt(L,27,'SPARK QUANTILE MERGES     /     PROOF AND REPRODUCTION','Sans',7.7,gray)
    txt(W-L,27,f'{i}    /    7','SansB',8.5,teal,'right')
def end():
    print('bottom',round(y,1));c.showPage()
def para(s,sz=10.4,lead=15.15,gap=7.7,fn='Body',cl=ink,dx=0):
    global y
    pp=Paragraph(s,ParagraphStyle('P',fontName=fn,fontSize=sz,leading=lead,textColor=HexColor(cl),spaceBefore=0,spaceAfter=0,splitLongWords=0))
    _,h=pp.wrap(w-dx,900)
    pp.drawOn(c,L+dx,y-h)
    y-=h+gap
def sub(s):
    global y
    y-=12.3;txt(L,y,s,'SansB',11.7,teal);y-=7.2
def eq(s):
    global y
    para(s,11.15,16,7.5,'Sans',teal,15)
def box(s):
    global y
    p=Paragraph(s,ParagraphStyle('box',fontName='Sans',fontSize=10.35,leading=15.5,textColor=HexColor(navy)))
    _,h=p.wrap(w-28,850)
    c.setFillColor(HexColor(sky)); c.rect(L,y-h-20,w,h+20,stroke=0,fill=1)
    c.setFillColor(HexColor(teal)); c.rect(L,y-h-20,3,h+20,stroke=0,fill=1)
    p.drawOn(c,L+14,y-h-10);y-=h+31
def table(rows,widths,left=(0,),fs=9.3,ht=23):
    global y
    assert sum(widths)==w
    for i,row in enumerate(rows):
        c.setFillColor(HexColor(navy if not i else ('#F0F5F7' if i%2 else '#FAFCFC')))
        c.rect(L,y-ht,w,ht,stroke=0,fill=1);x=L
        for k,(v,span) in enumerate(zip(row,widths)):
            fn='SansB' if not i else 'Sans'
            size=fs-.4 if not i else fs
            if fm.stringWidth(v,fn,size)>span-12:print('wide cell',v)
            txt(x+7 if k in left else x+span-7,y-ht/2-size*.35,v,fn,size,white if not i else navy,'left' if k in left else 'right')
            x+=span
        y-=ht
    rule(y); y-=11
def ref(num,s,t,u):
    global y
    txt(L,y-10,'['+str(num)+']','SansB',9.1,teal)
    para('<b>'+s+'</b> '+t+'  <link href="'+u+'" color="#006B65">Source ↗</link>',9.45,13.65,7.5,'Sans',ink,26)
page(1,'Main finding','When Spark quantile summaries|retain almost every value')
para('<b>Abstract.</b> Spark estimates percentiles by combining summaries of local data. We construct distinct, evenly partitioned values for which every binary merge tree retains nearly the entire input. The proof contradicts two complexity estimates for Spark’s merge rule. A finite probability bound shows why the effect also occurs on ordinary random inputs.')
box('<b>With 256 partitions of 5,000 values each</b>, the balanced merge of independent pseudorandom samples retained 1,279,614 of 1,280,000 inputs. Spark serialized that summary into 30,710,760 bytes. A packed array of the original doubles takes 10,240,000 bytes.')
sub('The claims and the counterexample')
para('Let P be the number of nonempty partitions, b ≥ 4 an integer, ε = 1/(2b) the rank-error parameter and N = bP. Count the sample tuples processed at the driver. Each tuple occupies a constant number of words. The comparisons below use P tending to infinity through squares.')
table([('Cost under the stated schedule','Literature estimate','On our inputs'),
('Sequential driver fold [1], Eq. (7)','Θ(bP log P)','Θ(bP²)'),
('Depth-two driver memory [2], Table V','O(b√P log P)','Θ(bP)'),
('Depth-two driver work [2], Table V','O(b√P log P)','Θ(bP√P)')],[238,158,120],left=(0,),fs=9.25,ht=24)
para('Cao, Saloni and Harrison [1] analyze a sequential driver fold. Harrison and Cao [2] correct the scheduling model for Spark 3.5.5. The second analysis still treats merged summaries as if they retain the classical logarithmic space bound. The table tests the Spark GK Sketch row in [2], separately from any exact selection step.')
sub('Why the discrepancy matters')
para('For fixed b, summarizing more partitions can leave a linear amount of state at the root. Balancing the tree reduces the work, yet the final summary can still contain almost every key. The result also applies when ε ≤ 1/P and when the local input size grows much faster than 1/ε (page 3).')
para('The original Greenwald–Khanna streaming theorem [3] remains intact. Our result concerns the merge operation in Spark [5–7]. Prior engineering reports already describe slow merging [8, 9]. The mathematical contribution is a family of lower bounds, including one that holds simultaneously for every merge order.',10.1,14.8)
end()
page(2,'Counterexample','A construction for every merge tree')
para('<b>Model.</b> Use finite ordered keys, exact threshold arithmetic and a common ε = 1/(2b). A sample (v, g, Δ) stores a key, positive integer weight and nonnegative uncertainty. We count post-compression samples. The following are the relevant Spark operations [5].')
para('<b>Insert.</b> A new row receives weight 1 and uncertainty ⌊t/b⌋ at local insertion count t, with zero for a new first key or a final buffered key at the end of the list. The buffer is sorted before insertion. <b>Merge.</b> In a sorted merge, a sample gains ⌊n′/b⌋ uncertainty if the other child of size n′ has emitted at least one sample and has another pending. Equal keys from the right child come first.')
para('<b>Compress.</b> Scan right to left, preserving the first and last samples. At size n, absorb a left sample into the current right sample exactly when')
eq('g<sub>left</sub> + g<sub>right</sub> + Δ<sub>right</sub> &lt; n/b.')
para('Only the right weight changes, to the sum. A second sweep changes nothing since a failed test stays failed as weights grow. The extrema and total weight are preserved.')
sub('Theorem 1. Nearly all samples survive')
para('Give partition i, for 0 ≤ i &lt; P, the b keys jP + i in increasing order, 0 ≤ j &lt; b. At any node covering p leaves, every one of the (b − 2)p keys with 1 ≤ j ≤ b − 2 survives with g = 1 and Δ = p − 1. Thus the node has at least (b − 2)p + 2 samples. The same conclusion holds for one 0, b − 2 copies of 1 and one 2 per leaf, counting occurrences.')
para('<b>Proof.</b> Call the top key from each leaf high. At a leaf the threshold is 1. Every sample has weight 1 and uncertainty 0. Inductively, for p ≥ 2 the high samples alone have weights 1 and p − 1 in sorted order. The first high sample has Δ ≥ p − 2 and the last has Δ = 0.')
para('To prove the induction, merge two children. The first high sample has weight 1. If it comes from r leaves, it gains p − r uncertainty, since the other child has already emitted its low keys and still has its last high key. Its new Δ is at least p − 2, also when r = 1. All other high weights sum to p − 1. The last key has Δ = 0, so the scan absorbs exactly these other high weights into it. Adding the first would reach p and fail the strict test.')
para('The first high sample can absorb no middle key since 1 + 1 + (p − 2) = p. All middle keys interleave the opposite child and reach Δ = p − 1. Each therefore rejects its left neighbor. The minimum survives as well. This proves the claim, including the case of ties.  □')
sub('Corollary. Work is determined by leaf depths')
para('Merging lists of lengths u and v scans Θ(u + v) tuples. Summing over internal nodes gives Θ(b Σ<sub>i</sub> depth(i)), since each leaf contributes once per ancestor. A sequential fold takes Θ(bP²) and a perfect binary tree Θ(bP log P). These are tight worst cases because no merge can produce more samples than its inputs.',10.1,14.5)
end()
page(3,'Generalization','Why the lower bound persists')
sub('The depth-two schedule')
para('Take P = k² with k ≥ 3. In Spark 3.5.5 the default tree aggregation [6] reduces the P inputs to k groups of k by partition index modulo k. The driver then folds k summaries, in arrival order. By Theorem 1, after t groups its summary contains Θ(bkt) tuples. Thus driver work is Θ(bk³), and peak logical summary space is Θ(bk²), even if each incoming state is immediately released. The upper bounds follow by counting all original rows in the groups processed.')
sub('Lemma 2. Weight in an interval')
para('Write R(x) for the number of original keys ≤ x, and L(x) for the sum of retained weights at keys ≤ x. At size n,')
eq('0 ≤ R(x) − L(x) ≤ ⌊n/b⌋.')
para('<b>Proof.</b> Break ties consistently with the code, putting earlier equal keys before new ones at insertion and the right child first at merge. Write L<sub>i</sub> for cumulative weight through sample i. Maintain g<sub>i</sub> + Δ<sub>i</sub> ≤ ⌊n/b⌋ + 1 and L<sub>i</sub> ≤ rank(i) ≤ L<sub>i</sub> + Δ<sub>i</sub> for its true one-based rank. These imply the lemma for every cut in this order. Indeed the last sample below the cut gives the lower bound, and the first sample y above it gives R − L ≤ g<sub>y</sub> + Δ<sub>y</sub> − 1. Empty sides use zero or total weight.')
para('Both invariants hold initially. In a sorted batch, insert keys in order before compressing. Each old cumulative weight changes exactly as its rank does. A new key’s rank minus its cumulative weight is the old deficit at that cut, covered by its assigned Δ. At either extreme this deficit is zero. The first invariant holds by construction.')
para('In a merge, each sample’s rank gains the opposite raw prefix size, and its cumulative weight gains the opposite prefix weight. Their difference is covered by the added uncertainty, since outside the opposite range its deficit is zero. The first invariant follows from ⌊a⌋ + ⌊d⌋ ≤ ⌊a + d⌋. Deleting into a successor preserves every surviving cumulative weight and rank. The strict compression test maintains the first invariant.  □')
sub('Theorem 3. Arbitrarily large local partitions')
para('Use s = mb keys per leaf, m ≥ 1, with one minimum below a common interval I = (u, v], one maximum above it and all other keys inside it. At a node covering p leaves, the weight inside I is at least (s − 2)p − mp by Lemma 2. Every surviving sample inside I has gained exactly m(p − 1) uncertainty along its path, as all sibling lists bracket I. Its weight is at most m, since it started at 1 and any absorption must keep its weight below the threshold minus its uncertainty. Hence')
eq('S ≥ ((s − 2)p − mp)/m = (b − 1 − 2/m)p.')
para('For instance, take b = m = P. Then N = P³, ε = 1/(2P), and εs = P/2 grows without bound. Sequential work is Ω(P³), compared with O(P² log P) in [1]. Depth-two driver memory is Ω(P²), compared with O(P<super>3/2</super> log P) in [2]. The contradictions persist even with large local summaries and small ε.',10.1,14.7)
end()
page(4,'Random inputs','A probability bound for every merge order')
para('Suppose each of the P leaves receives b independent observations from the same continuous distribution, with all leaves independent. Ranks have the law of those from independent uniforms on [0, 1]. Use the uniform coordinates for the proof.')
sub('Theorem 4. Finite sample guarantee')
para('Fix 0 &lt; a &lt; 1/2 and d &gt; 0. With the following probability or higher, every binary merge tree on the given leaves retains at least (1 − 2a − d − 1/b)N tuples.')
eq('1 − 2P exp(−ab) − exp(−Nd²/(4a + d))')
para('<b>Proof.</b> Take I = (a, 1 − a]. Each leaf has a point below and a point above I except on an event of probability at most 2(1 − a)<super>b</super>. A union bound controls all leaves simultaneously. Under this condition every survivor in I has weight 1, by the same argument as in Theorem 3 with m = 1. Lemma 2 says that the weight retained in I is at least its raw count minus P.')
para('The count outside I has the binomial law with mean 2aN. The multiplicative Chernoff upper-tail inequality gives the last exponential term for exceeding (2a + d)N. Both events are properties of the input alone. This proves the claim even when the tree is selected after seeing the observations.  □')
box('<b>SQL default accuracy 10,000.</b> Set b = 5,000, P = 256, a = 0.004, d = 0.001. The lower bound is 99.08% retention with failure probability below 0.00000106. This is an analytical bound for continuous observations. The pseudorandom trial on page 6 is a separate check.')
sub('Theorem 5. Fixed accuracy and a growing balanced tree')
para('For fixed b ≥ 50 and P a power of two tending to infinity, a fixed perfect binary merge tree retains at least 76% of all rows with probability tending to one.')
para('<b>Proof.</b> Now set a = 0.1. For each level with sibling size s = 1, 2, 4, …, P/2 in leaves, let M<sub>s</sub> count the s-leaf blocks that fail to bracket I. A survivor in I can gain at most s extra units of weight capacity when its sibling at that level fails. Each failed block has at most bs possible survivors opposite it. Thus the excess of total weight over tuple count inside I is at most b Σ<sub>s</sub> s² M<sub>s</sub>.')
para('Put ρ = 0.9<super>b</super>. At each level, the blocks are independent with failure probability ≤ 2ρ<super>s</super>. The expectation of Z = Σ<sub>s</sub> s² M<sub>s</sub>/P is at most 2ρ/(1 − ρ)² &lt; 0.0105, summing over all positive s. Its standard deviation is at most Σ<sub>s</sub> √(2s³ρ<super>s</super>/P) = O(1/√P) by the triangle inequality in L², without independence between levels. The raw fraction in I tends to 0.8 in probability. Subtracting 1/b and Z leaves more than 0.76 with probability tending to one.  □')
end()
page(5,'Sensitivity to partition size','What changes with one more row?')
para('The alignment of partition size and error tolerance matters. This section gives tight worst-case bounds for perfect binary trees even when the partition size is not a multiple of b. Here b ≥ 4 and the common number s ≥ b of rows per leaf are fixed as P increases.')
sub('Theorem 6. Two regimes for a perfect binary tree')
para('Write α = s/b, P = 2<super>h</super> and {x} = x − ⌊x⌋. Define')
eq('D<sub>h</sub> = Σ<sub>j = 0,…,h−1</sub> {2<super>j</super> α}.')
table([('Reduced denominator of α','Worst root size','Worst total merge work'),
       ('Power of two, including 1','Θ(N)','Θ(N log P)'),
       ('Has an odd factor greater than 1','Θ(N/log P)','Θ(N log log P)')],[213,125,178],fs=9.1,ht=24)
para('<b>Proof.</b> Track a surviving sample through its ancestors using C = n/b − Δ. In a merge with a sibling containing t rows, C increases by {t/b} when the sample interleaves, and by t/b otherwise. C starts nonnegative. If a weight ever grows, the resulting weight is strictly less than C. Thus at the root each C is at least D<sub>h</sub>, and g ≤ max(1, C).')
para('For each right sample indexed i ≥ 3 in the final list, the preceding survivor failed to merge into it, so g<sub>i−1</sub> + g<sub>i</sub> ≥ C<sub>i</sub>. The first pair is exempt because the minimum is protected. Summing gives (S − 2)D<sub>h</sub> ≤ 2N. We also have S ≤ N.')
para('For a matching example use the common interval construction on page 3 with s rows per leaf. Every survivor inside the interval has C ≤ α + D<sub>h</sub>. By Lemma 2 its total retained interval weight is at least (s − 2)P − ⌊N/b⌋. This is a positive constant fraction of N. The resulting lower bound is Ω(N/(1 + D<sub>h</sub>)), and it holds simultaneously at every subtree height.')
para('If the reduced denominator is a power of two, the summands eventually vanish. Otherwise every summand is at least the reciprocal of that denominator. Hence D<sub>h</sub> is bounded or Θ(h), respectively. At height j the total input to the next merge level is of order N/(1 + D<sub>j</sub>) in the worst case. Sum over 0 ≤ j &lt; h for the stated work bounds.  □')
sub('Sequential folds behave differently')
para('If f = {s/b} &gt; 0, each subsequent leaf adds at least f to C. All but the last r leaves produce survivors with C ≥ rf. The same adjacent-pair argument gives S ≤ 2 + rs + 2N/(rf). Taking r = ⌈√P⌉ gives O(√P) at fixed s, b. Thus adding one row to every b-row partition forces a sublinear root in a sequential fold. We do not assert tightness of this last upper bound.',10.1,14.7)
end()
page(6,'Reproduction','What the Spark code retained')
para('All 54 configurations matched on Spark 3.5.5 and 4.3.0. The Scala probe calls PercentileDigest.add, merges the resulting QuantileSummaries and uses Spark’s PercentileDigestSerializer on the root.')
sub('Default SQL accuracy, P = 256 and N = 1,280,000')
table([('Data','Schedule','Samples','Retained','Digest bytes'),
 ('Distinct, interleaved','Balanced','1,279,500','99.961%','30,708,024'),
 ('Pseudorandom','Balanced','1,279,614','99.970%','30,710,760'),
 ('Three distinct keys','Balanced','1,279,500','99.961%','30,708,024'),
 ('Distinct, interleaved','Two levels','1,279,580','99.967%','30,709,944'),
 ('Pseudorandom','Two levels','1,279,307','99.946%','30,703,392')],[139,94,90,83,110],left=(0,1),fs=9.05,ht=20.5)
para('Spark uses 24 header bytes and 24 bytes per tuple, versus 8N bytes for packed doubles. We measured one encoded intermediate state, excluding JVM overhead and transport compression. SQL returns the requested percentile values.')
sub('A fixed input multiset, two ways of partitioning it')
para('Here b = 50 and P = 1,024. All runs contain exactly the integers from 0 through 51,199. Interleaving assigns consecutive integers cyclically to partitions. The control gives each partition a disjoint consecutive range. Work is the sum of both input lengths over all binary merges.')
table([('Data','Schedule','Samples','Merge input tuples'),
('Interleaved','Sequential','49,174','25,208,761'),
('Disjoint ranges','Sequential','70','125,216'),
('Interleaved','Balanced','49,166','499,170'),
('Disjoint ranges','Balanced','67','136,826')],[137,117,102,160],left=(0,1),fs=9.1,ht=20.5)
sub('A separate local Spark job')
para('With Spark 3.5.5 and two local worker threads, we ran RDD.treeAggregate with the single-column insert and compress-then-merge operations of StatFunctions. At b = 5,000 and P = 256, the 16 incoming driver summaries totaled 1,279,648 samples. The root retained <b>1,279,583</b>. The public approxQuantile run and the instrumented job both returned 639,871 for the median. Arrival order can change the last few counts.')
para('The job used a 768 MiB driver heap. The tables use fixed merge orders. Spark 4.3.0 routes approxQuantile through the SQL aggregate [7]. The depth-two driver model here applies to 3.5.5.',9.7,14.05)
end()
page(7,'Evidence and limitations','What is new, and what remains open')
para('The 2001 Greenwald–Khanna theorem applies to a particular sequential algorithm [3]. The distinction between one-way merging and unrestricted merge trees is well established [4]. Spark changed its merge rule to address a rank-error issue in the 3.0.0 release [8]. These results concern the cost of that particular rule. They neither refute the original theorem nor establish a rank-error defect.')
para('In April 2024 Tanel Kiis reported empirical quadratic behavior and ineffective compression [9]. The contribution here is the proof for all merge orders, the random-input bounds and the consequences for [1, 2]. A search of the literature, Spark issues and pull-request discussions found no earlier proof of those claims. Priority remains unverified. The two specific estimates are recent and have overlapping authors.')
para('Counts in the proof use unbounded integers and exact floors. The tests use finite doubles and verify the integral merge thresholds in the examples. Fixed machine limits preclude literal infinite families. The results do not estimate the prevalence of these partition sizes in production. A remaining question is how tightly one can bound nonintegral sequential folds while preserving Spark’s deterministic rank guarantee.')
sub('Sources and code locations')
ref(1,'I. Cao, J. J. Saloni and D. A. G. Harrison.','A Quick and Exact Method for Distributed Quantile Computation. Extended version of IEEE BigData 2025, §IV-E2, p. 6, Eq. (7).','https://arxiv.org/pdf/2511.12025#page=6')
ref(2,'D. A. G. Harrison and I. Cao.','TreeRedux: Separating Concerns in Spark’s Distributed Tree Aggregation. arXiv:2609.06982v1 (2026), §VI-B and Table V, Spark GK Sketch row.','https://arxiv.org/abs/2609.06982v1')
ref(3,'M. Greenwald and S. Khanna.','Space-Efficient Online Computation of Quantile Summaries. ACM SIGMOD 2001, pp. 58–66.','https://doi.org/10.1145/375663.375670')
ref(4,'P. K. Agarwal et al.','Mergeable Summaries. ACM Transactions on Database Systems 38(4), 2013. See the treatment of deterministic quantile summaries.','https://doi.org/10.1145/2500128')
gh='https://github.com/apache/spark/blob/'
q='sql/catalyst/src/main/scala/org/apache/spark/sql/catalyst/'
core='sql/core/src/main/scala/org/apache/spark/sql/execution/stat/StatFunctions.scala'
ref(5,'Apache Spark 3.5.5.','QuantileSummaries.scala. See withHeadBufferInserted, merge, compressImmut. The reproduction also checks the Spark 4.3.0 classes.',gh+'v3.5.5/'+q+'util/QuantileSummaries.scala')
ref(6,'Apache Spark 3.5.5.','StatFunctions.multipleApproxQuantiles. See also RDD.treeAggregate in core/src/main/scala/org/apache/spark/rdd/RDD.scala.',gh+'v3.5.5/'+core)
ref(7,'Apache Spark 4.3.0.','StatFunctions.multipleApproxQuantiles. The aggregate and serializer are in catalyst/expressions/aggregate/ApproximatePercentile.scala.',gh+'v4.3.0/'+core)
ref(8,'Apache Spark, SPARK-29336.','Merge accuracy fix, October 2019, released in 3.0.0. See also PR #26029 and the related performance report SPARK-46706.','https://issues.apache.org/jira/browse/SPARK-29336')
ref(9,'T. Kiis, SPARK-47836.','Performance problem with QuantileSummaries, 12 April 2024. Includes a benchmark and a conjecture on sequential merge time.','https://issues.apache.org/jira/browse/SPARK-47836')
end()
c.save()
