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
c=canvas.Canvas(sys.argv[1] if len(sys.argv)>1 else 'rankmerge_report.pdf',pagesize=(W,H),invariant=1)
c.setTitle('RankMerge | Deterministic approximate percentiles for Spark')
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
    txt(L,27,'RANKMERGE     /     SPARK SQL EXTENSION','Sans',7.7,gray)
    txt(W-L,27,f'{i}    /    6','SansB',8.5,teal,'right')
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
import csv
base=Path(__file__).resolve().parent
rows=list(csv.DictReader((base/'results/summary.csv').open()))
def lookup(ver,kind,order='sql',p=None,a=None):
    sel=[r for r in rows if r['version']==ver and r['data']==kind and r['order']==order and (p is None or int(r['P'])==p) and (a is None or int(r['A'])==a)]
    assert len(sel)==1,sel
    return sel[0]
def num(r,k):return float(r[k])
def fmt(r,k):return f"{num(r,k):,.1f}"
def speed(r):return f"{num(r,'speedup'):.2f}×"
versions=['3.5.5','4.3.0']
jobs=[('random','One group, 64 partitions'),('grouped','8 groups, 16 partitions'),('uneven','16 uneven groups, 37 partitions'),('few','One group, 4 partitions')]
page(1,'Results','RankMerge  /  Deterministic approximate|percentiles for Apache Spark')
para('RankMerge is an opt-in Spark SQL aggregate. It returns observed values within Spark’s documented rank bounds after any sequence of merges. It needs neither a row count nor a planned merge order. Two version-specific JARs and a PySpark wrapper accompany this report.')
box('<b>Default accuracy, 320,000 random values in 64 partitions.</b> The median local SQL query fell from 3.28 s to 0.60 s on Spark 3.5.5 and from 2.55 s to 0.55 s on Spark 4.3.0. Both versions returned valid ranks in all trials.')
sub('Complete Spark SQL actions')
tab=[('Workload','Rows','Accuracy','3.5.5 gain','4.3.0 gain')]
for k,title in jobs:
    xx=[lookup(v,k) for v in versions]
    tab.append((title,f"{int(xx[0]['N']):,}",f"{int(xx[0]['A']):,}",speed(xx[0]),speed(xx[1])))
table(tab,[204,78,78,78,78],fs=9.25,ht=23)
para('Gain is median stock time divided by median RankMerge time. Values below 1 indicate a slowdown. All SQL actions ran on two local worker threads with cached inputs. These results include planning, aggregation, shuffle and result collection. Page 4 gives timings and variability.')
sub('The original stress test')
para('In the direct JVM test with 256 partitions of 5,000 independent pseudorandom doubles, the stock balanced merge retained 1,279,614 values and RankMerge retained 20,000. The encoded root shrank from 30,710,760 to 160,072 bytes. The input size allows six full rounds of compaction here. Page 5 includes different input sizes and a case where the stock summary is substantially smaller.')
sub('When to use it')
para('The strongest candidates are repeated, high-accuracy percentile queries with many overlapping partial summaries. Run both implementations on the intended workload before switching. The four-partition low-accuracy job was slower in Spark 3.5.5, and the new state can be larger when the existing algorithm compresses well.')
para('The extension leaves Spark’s original functions in place. Its guarantee concerns rank [4]. Two valid merge orders can return different values. The measurements do not cover cluster networks, managed runtimes or stateful streaming.',9.7,14.25,6,'Sans',gray)
end()
page(2,'Correctness','Rank accuracy under every merge tree')
para('Let A be a positive integer accuracy, B = max(A, 2), and N the input size. A level j entry is an input key of weight w = 2<super>j</super>. New keys enter level zero. Merges add the counts and error counters, then feed the second state’s retained keys into the same levels of the first. Keep the actual extrema. All weights are positive and their sum remains N.')
sub('Rule and invariant')
para('Two identical keys of weight w may be replaced exactly by one of weight 2w. Upon reaching even capacity K<sub>j</sub>, sort the whole level. In each adjacent pair keep the larger key at twice its weight in the next level. Clear the original level. Charge w once for the whole batch if any pair differs, and zero otherwise. Denote the sum of all charges by D.')
para('Let F(x) be the count of inputs ≤ x and G(x) the retained weight ≤ x. For any x, at most one sorted pair straddles x. That pair decreases G(x) by w. Exact carries leave it unchanged. Disjoint subtrees add their errors. Induction on insertions, unions and compactions therefore gives')
eq('0 ≤ F(x) − G(x) ≤ D    for every cut x, including strict cuts.')
sub('Budget without a stream-length estimate')
para('Levels 0 to 5 each have capacity 4B. Partition subsequent levels into consecutive groups indexed by r = 0, 1, …, of lengths L<sub>r</sub> = 4 · 2<super>r</super>. Each level in group r has capacity 2B L<sub>r</sub> (r + 1)(r + 2). The sum of the reciprocals is')
eq('6/(4B) + Σ<sub>r ≥ 0</sub> 1/[2B(r + 1)(r + 2)] = 2/B.')
para('Every original unit of weight passes through a given level at most once. A transfer between machines moves that unit without compacting it again at an earlier level. Hence at most N/(2<super>j</super>K<sub>j</sub>) full compactions occur at level j throughout the tree. Summing their charges yields D ≤ 2N/B ≤ 2N/A. The proof permits arbitrary unbalanced trees and interleaved updates. No step draws a random number.')
sub('Converting a request into an observed value')
para('For 0 &lt; p &lt; 1 let k = ⌈pN − D/2⌉. Return the minimum if k ≤ 0. Otherwise choose the first key v whose cumulative retained weight reaches k. Then F(v) ≥ k and F(&lt;v) ≤ k − 1 + D. The ranks occupied by v therefore intersect [k, k + D]. This interval lies inside')
eq('[⌊(p − 1/A)N⌋,  ⌈(p + 1/A)N⌉].')
para('Indeed, k ≥ pN − D/2 and k + D = ⌈pN + D/2⌉. When k ≤ 0 the requested interval contains rank 1. At p = 0 and p = 1 return the true extrema. The argument is simultaneous for all probabilities and includes duplicates. The implementation evaluates k using the exact binary64 probability and decimal arithmetic.',10.1,14.6)
end()
page(3,'Complexity','Space and total work')
para('Consider a single group, and count machine words in the usual comparison model. Write H = 1 + ⌈log₂ max(1, N/B)⌉ and let M(N) = B H² log²(2 + H). All bounds use the common accuracy A and the capacities on page 2. Empty states take constant space.')
sub('Theorem 1. The space bound is independent of partition count')
para('Every intermediate summary has O(min(N, M(N))) retained keys for N ≥ 1, even under arbitrary merge trees. At level j, each retained key consumes 2<super>j</super> units of weight and the level has fewer than K<sub>j</sub> keys. A computable bound is')
eq('S ≤ Σ<sub>j ≥ 0</sub> min(⌊N / 2<super>j</super>⌋, K<sub>j</sub> − 1).')
para('The terms at j ≥ H sum to at most 2B. Below H the group index is O(log(2 + j)), and its length is O(1 + j). Thus each capacity is O(B(1 + j) log²(2 + j)). Summing proves the claim. The raw weight bound gives S ≤ N. Geometric allocation and scratch space obey the same order since each level has held at most min(⌊N/2<super>j</super>⌋, K<sub>j</sub>) keys at any earlier time. Level metadata costs O(1 + log N).')
sub('Theorem 2. A sequential fold avoids quadratic merge work')
para('Across all compactions in any tree, level j sorts at most N/2<super>j</super> keys. The implementation uses mergesort with bounded base cases. Since log K<sub>j</sub> = O(log(2B) + log(2 + j)), sorting work summed over levels is O(N log(2B)). Exact carries and promotions cost O(N) because each pair eliminates a representative. These bounds cover work inside leaves as well.')
para('Let W be the sum of the numbers of retained entries and level headers in the incoming, right-hand states. Scanning them costs O(W). Dynamic entry arrays grow geometrically. Growing the outer level arrays by one costs at most O((1 + log N)²) per accumulator lifetime. Consequently an arbitrary P-leaf computation costs O(N log(2B) + P M(N)) before final queries, also covering a bounded number of state encodings per edge.')
para('For a sequential in-memory fold into one persistent accumulator, W = O(N) since its inputs are disjoint leaf summaries. All metadata growth is linear in total, using log²(2 + n) = O(n) on nonempty leaves and the root. Total work is O(N log(2B)) for nonempty leaves. This excludes repeated external serialization of the growing accumulator.')
sub('Queries and storage')
para('For Q requests, sort copies of occupied levels, order the requested ranks and scan using a heap. This costs O(S log(2S) + Q log(2Q) + log(2N)) time and O(S + Q + log(2N)) temporary words. The encoded state uses 44 + 4L + 8S bytes with L allocated levels. These are per-group bounds. Many simultaneous groups and Spark’s shuffle buffers require additional memory.',10.1,14.45)
sub('Sequential merges in the direct Spark 4.3.0 test')
para('At A = 100 and 50 random values per partition, increasing the partition count from 256 to 512 to 1,024 took stock time from 126 to 423 to 1,611 ms. RankMerge took 1.86, 2.55 and 4.57 ms. These are medians for the full JVM workload described on page 5.',10.1,14.45)
end()
page(4,'End-to-end benchmark','SQL timings and variability')
para('Each cell gives the median time in milliseconds and the observed minimum–maximum range. Each engine ran five measured actions per workload, in alternating order. One pair of warm-up actions per workload was excluded. Inputs were cached and materialized first. Timing began before the SQL call and ended after result collection.')
def rng(r,m):
    return f"{num(r,m+'_ms'):,.0f}  ({num(r,m+'_min_ms'):,.0f}–{num(r,m+'_max_ms'):,.0f})"
for ver in versions:
    sub('Spark '+ver)
    t=[('Workload','Stock, ms','RankMerge, ms','Gain')]
    for k,label in [('random','64 partitions'),('grouped','8 equal groups'),('uneven','16 uneven groups'),('few','4 partitions, A = 100')]:
        r=lookup(ver,k)
        t.append((label,rng(r,'spark'),rng(r,'rankmerge'),speed(r)))
    table(t,[140,154,154,68],fs=9.05,ht=21)
sub('What the runs measured')
para('Both aggregates computed the minimum, 1st percentile, median, 95th and 99th percentiles and maximum together. The SQL driver checked answers against independently sorted input groups. All 80 measured actions across both versions passed, including the stock implementation. We make no claim of a stock accuracy bug.')
para('The first, second and fourth workloads used a Scala driver, four shuffle partitions, adaptive execution disabled and an 850 MiB heap. Physical plans were checked for an exchange and the requested function. The uneven workload used a PySpark driver with default adaptive execution, three shuffle partitions and a 690 MiB heap. Squaring a uniform random variable produced unequal groups of 16,336 to 127,955 rows.')
sub('Benchmark environment and limitations')
para('All jobs ran locally on Linux with OpenJDK 21.0.13 and two Spark worker threads. Spark 3.5.5 used Scala 2.12, and 4.3.0 used Scala 2.13. The jobs shared a host with other activity. Five observations reveal considerable variation, especially in the small job. Ratios compare aggregates within the same workload and version. They should not be used to predict a cluster-wide speedup or to compare Spark releases.')
end()
page(5,'Direct JVM benchmark','Where time and space go')
para('These tests use stock PercentileDigest and QuantileSummaries directly [5]. SPARK-47836 [6] motivated the sequential tests on page 3. Each timed interval includes leaf creation, all scheduled binary merges and a query for twelve probabilities. Data generation, sorting the reference input, validation and final serialization are outside the interval. Numbers below use Spark 4.3.0 and five measured trials.')
examples=[
 ('Random, balanced','iid','balanced',256,10000),('Cyclic, balanced','cyclic','balanced',256,10000),
 ('Random, two levels','iid','two',256,10000),('Three keys, balanced','ties','balanced',256,10000),
 ('Disjoint ranges','ranges','balanced',256,10000),('Skewed, 64 leaves','skew','balanced',64,10000),
 ('Random, 16 leaves','iid','balanced',16,1000),('Random, 4 leaves','iid','balanced',4,100),
 ('Random, 1 leaf','iid','balanced',1,100)]
t=[('Workload','Stock ms','New ms','Gain','Stock bytes','New bytes')]
for label,op,order,p,a in examples:
    r=next(x for x in rows if x['version']=='4.3.0' and x['data']==op and x['order']==order and int(x['P'])==p and int(x['A'])==a and (p!=256 or x['N']=='1280000'))
    t.append((label,fmt(r,'spark_ms'),fmt(r,'rankmerge_ms'),speed(r),f"{int(r['spark_root_bytes']):,}",f"{int(r['rankmerge_root_bytes']):,}"))
table(t,[138,71,67,56,98,86],fs=8.95,ht=21.4)
para('The first five rows use 256 partitions of 5,000 values, A = 10,000. The skewed run has 790,080 rows, 85% zeros in expectation, with lognormal positive values. The final three use 1,280,000 random rows at A = 1,000, 100 and 100. Bytes refer to the serialized root. The machine ran each comparison in one JVM with three active processors, a 1,080 MiB heap limit and serial garbage collection.',9.85,14.1)
sub('Why the size ratio is workload-specific')
para('With default accuracy the first six levels hold 40,000 entries each before compaction. On the balanced random test, 1,280,000 = 20,000 × 64. Six rounds leave 20,000 entries and a deficit bound of 192. The largest observed distance from a target to the nearest rank of the returned value across the twelve requests was 26 rows, within the nominal tolerance of 128.')
para('At 5,001 rows per partition the same test gave 162,120 bytes versus 30,713,736. In the original test the encoded leaf total was 10,252,288 bytes versus 30,726,144. The roughly 192-fold root reduction thus cannot be applied to total network traffic. On disjoint ranges the stock root was slightly smaller, and on one low-accuracy partition it was about 10.7 times smaller.')
para('The raw CSV files contain all 32 JVM comparisons, including sequential folds. They report individual phases, observed sample counts, serialized bytes, total leaf bytes and rank checks. Peak single-state counts exclude array slack and temporary objects. No peak resident memory claim is made.',9.75,14.15,5,'Sans',gray)
end()
page(6,'Verification and references','Evidence, limitations and prior work')
sub('Checks run against each release')
para('The validator checked 7,670 states, 165,466 prefix counts and 584,293 rank requests per build. It covered binary streams through length nine, random merge trees, uneven splits, highly repeated keys, ascending and descending orders, subnormal floats, signed zeros, infinities and NaNs. It compared against sorted ground truth using exact arithmetic for rank endpoints and verified serialization round trips. A repeated doubling test reached 2<super>62</super> equal observations and checked the overflow guard.')
para('Separate tests exercised the compiled SQL extension and the PySpark wrapper. They covered scalars, arrays, dates, timestamps, decimal values, 64-bit integers above 2<super>53</super>, empty inputs, invalid arguments, nulls and NaN behavior. The theorem is a mathematical proof. The code has executable checks and has not been formally verified.')
sub('Integration limits')
para('The SQL function keeps native integer keys and supports decimals up to precision 18. SQL orders NaN last. The DataFrame-style helper mirrors the double-valued input domain and skips NaNs. Exact requests may retain every row. JVM arrays, heap limits, the signed 64-bit count and Spark’s per-record limits still apply. A serialized state is private to this extension. It cannot replace a stored stock state in place.')
sub('Relation to earlier work')
para('Sorted pair reduction is classical [1]. Agarwal et al. distinguish unrestricted merging from methods that require the final stream length [2]. Their Section 3.2 conjectures a linear space lower bound for deterministic comparison summaries. Karnin and Liberty give a related deterministic compactor theorem [3], whose displayed capacity uses n. Here the capacity depends on level and accuracy alone. The resulting construction works without a horizon and gives a sublinear comparison summary at fixed accuracy. We do not claim priority or an optimal space bound.')
ref(1,'G. S. Manku, S. Rajagopalan and B. G. Lindsay.','Approximate Medians and other Quantiles in One Pass and with Limited Memory. SIGMOD 1998.','https://research.ibm.com/publications/approximate-medians-and-other-quantiles-in-one-pass-and-with-limited-memory')
ref(2,'P. K. Agarwal et al.','Mergeable Summaries. ACM TODS 38(4), 2013, §3.2.','https://doi.org/10.1145/2500128')
ref(3,'Z. Karnin and E. Liberty.','Discrepancy, Coresets, and Sketches in Machine Learning. COLT 2019, Appendix A, Theorem 11.','https://proceedings.mlr.press/v99/karnin19a/karnin19a.pdf')
ref(4,'Apache Spark.','DataFrame.approxQuantile, documented deterministic rank inequality.','https://spark.apache.org/docs/4.3.0/api/python/reference/pyspark.sql/api/pyspark.sql.DataFrame.approxQuantile.html')
ref(5,'Apache Spark.','ApproximatePercentile.scala, including PercentileDigest, v4.3.0.','https://github.com/apache/spark/blob/v4.3.0/sql/catalyst/src/main/scala/org/apache/spark/sql/catalyst/expressions/aggregate/ApproximatePercentile.scala')
ref(6,'T. Kiis.','SPARK-47836, performance problem with QuantileSummaries. April 2024.','https://issues.apache.org/jira/browse/SPARK-47836')
end()
c.save()
