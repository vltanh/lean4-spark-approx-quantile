"""Small independent exact-arithmetic model. Python 3.10+, no dependencies."""
import csv
from functools import lru_cache
from itertools import permutations
from math import exp, log, sqrt
from pathlib import Path
from random import Random

def compress(q, b, n):
    if len(q) < 3:
        return tuple(q)
    kept = [q[-1]]
    for row in reversed(q[1:-1]):
        x, g, d = kept[-1]
        if (row[1]+g+d)*b < n:
            kept[-1] = x, g+row[1], d
        else:
            kept.append(row)
    return (q[0], *reversed(kept))

def flush(q, batch, b):
    """Stable merge of sorted new observations with existing samples."""
    n = sum(t[1] for t in q)
    z = []
    j = 0
    for i, x in enumerate(sorted(batch), 1):
        while j < len(q) and q[j][0] <= x:
            z.append(q[j])
            j += 1
        d = (n+i)//b if z and not (j==len(q) and i==len(batch)) else 0
        z.append((x,1,d))
    return compress(z+list(q[j:]),b,n+len(batch))

def merge(a, c, b):
    # Stable order: right child precedes left on equality.
    r = sum(g for _,g,_ in a)
    s = sum(g for _,g,_ in c)
    left = [(x,g,d+(s//b if c[0][0]<=x<c[-1][0] else 0)) for x,g,d in a]
    right = [(x,g,d+(r//b if a[0][0]<x<=a[-1][0] else 0)) for x,g,d in c]
    return compress(sorted(right+left,key=lambda t:t[0]), b, r+s)

def check(q, raw, b):
    n = len(raw)
    assert q[0][0] == min(raw) and q[-1][0] == max(raw)
    assert sum(g for _,g,_ in q) == n
    assert all(g>=1 and d>=0 and (g+d-1)*b<=n for _,g,d in q)
    assert all((q[i-1][1]+g+d)*b>=n for i,(_,g,d) in enumerate(q) if i>=2)
    assert q == compress(q,b,n)
    ordered=sorted(raw)
    j=0
    low=0
    for k,x in enumerate(ordered,1):
        if k<n and ordered[k]==x: continue
        while j<len(q) and q[j][0]<=x:
            low+=q[j][1]
            j+=1
        assert 0<=k-low<=n//b
        if j<len(q): assert k-low<=q[j][1]+q[j][2]-1

def exhaustive(p,b):
    @lru_cache(None)
    def trees(seq):
        if len(seq)==1:
            return (tuple((seq[0]+j*p,1,0) for j in range(b)),)
        return tuple(merge(a,c,b) for i in range(1,len(seq))
                       for a in trees(seq[:i]) for c in trees(seq[i:]))
    count=0
    for seq in permutations(range(p)):
        for q in trees(seq):
            count+=1
            check(q, range(p*b), b)
            assert tuple(t for t in q if p<=t[0]<(b-1)*p)==tuple((i,1,p-1) for i in range(p,(b-1)*p))
            assert [x[1] for x in q[-2:]]==[1,p-1] and q[-2][2]>=p-2
    trees.cache_clear()
    return count

def fuzz():
    rng=Random(5199)
    for rep in range(1200):
        b=rng.randrange(3,20)
        p=rng.randrange(2,18)
        s=rng.randrange(b,6*b+1)
        kind=rep%3
        pool=[]
        for i in range(p):
            if kind==0: a=[j*p+i for j in range(s)]
            elif kind==1: a=[rng.randrange(7) for _ in range(s)]
            else: a=[rng.randrange(20000) for _ in range(rng.randrange(1,4*b))]
            rng.shuffle(a)
            q=()
            step=rng.randrange(1,2*b)
            for j in range(0,len(a),step):
                q=flush(q,a[j:j+step],b)
                check(q,a[:j+step],b)
            pool.append((q,a,0,0))
        while len(pool)>1:
            rng.shuffle(pool)
            a,ra,la,ha=pool.pop()
            c,rc,lc,hc=pool.pop()
            q=merge(a,c,b)
            raw=ra+rc
            check(q,raw,b)
            lo=min(la+len(rc)%b,lc+len(ra)%b)
            hi=max(ha+len(rc)%b,hc+len(ra)%b)
            assert (len(q)-2)*lo<=2*len(raw)*b
            if kind==0:
                r=len(raw)//s
                assert len(q)*(s+hi) >= ((s-2)*r-len(raw)//b)*b
            pool.append((q,raw,lo,hi))
    print("Randomized exact-integer trials (including ties, unequal blocks and repeated flushes):",rep+1)

def compare():
    base=Path(__file__).resolve().parent
    def rows(name):
        with (base/name).open() as f:
            return [row[1:] for row in csv.reader(f)][1:]
    obs=rows("spark355.csv")
    assert obs==rows("spark430.csv") and len(obs)==54
    counted=0
    for kind,schedule,p,b,m,n,out,work,enc,raw in obs:
        p,b,m,n,out,work,enc,raw=map(int,(p,b,m,n,out,work,enc,raw))
        assert enc==24*(out+1) and raw==8*n
        if kind=="random" or n>52000: continue
        def partition(i):
            xs=[(p*j+i if kind=="striped" else i*m*b+j) for j in range(m*b)]
            return flush((),xs,b)
        total=0
        def join(x,y):
            nonlocal total
            total+=len(x)+len(y)
            return merge(x,y,b)
        def chain(it):
            it=iter(it)
            z=next(it)
            for q in it: z=join(z,q)
            return z
        def binary(i,k):
            if k==1:return partition(i)
            return join(binary(i,k//2),binary(i+k//2,k-k//2))
        if schedule=="binary": root=binary(0,p)
        elif schedule=="chain": root=chain(partition(i) for i in range(p))
        else:
            k=int(sqrt(p))
            root=chain(chain(partition(i) for i in range(j,p,k)) for j in range(k))
        assert (out,work)==(len(root),total)
        counted+=1
    print("Spark 3.5.5 and 4.3.0 matched on",len(obs),"rows. Exact model cross-checked",counted,"deterministic cases.")
if __name__=="__main__":
    print("Ordered labelled trees, b=5:",exhaustive(6,5))
    fuzz()
    compare()
    P,b,a,d=256,5000,.004,.001
    N=P*b
    fail=2*P*exp(-a*b)+exp(-N*d*d/(4*a+d))
    print("Uniform-over-trees retention fraction and upper bound on failure probability:",1-2*a-d-1/b, fail)
    assert fail<.000002
