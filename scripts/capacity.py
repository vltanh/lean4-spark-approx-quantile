"""Independent finite examples for the fixed-capacity theorems. Python 3.10+."""
from math import prod,lcm
from fractions import Fraction as Q
from itertools import combinations_with_replacement

class Sketch:
    def __init__(self,K):
        self.K=K
        self.b=[]
        self.events=[]
        self.n=self.d=0
        self.lo=self.hi=None
    def cap(self,j):
        return self.K[min(j,len(self.K)-1)]
    def push(self,j,x):
        while j>=len(self.b):
            self.b.append([])
            self.events.append(0)
        z=self.b[j]
        if z and z[-1]==x:
            z.pop()
            self.push(j+1,x)
            return
        z.append(x)
        if len(z)==self.cap(j):
            z.sort()
            if any(a!=b for a,b in zip(z[::2],z[1::2])):
                self.d+=1<<j
                self.events[j]+=1
            self.b[j]=[]
            for y in z[1::2]: self.push(j+1,y)
    def add(self,x):
        if not self.n: self.lo=self.hi=x
        self.n+=1
        self.lo=min(self.lo,x)
        self.hi=max(self.hi,x)
        self.push(0,x)
    def merge(self,other):
        assert other.n
        if not self.n: self.lo,self.hi=other.lo,other.hi
        self.lo=min(self.lo,other.lo)
        self.hi=max(self.hi,other.hi)
        self.n+=other.n
        self.d+=other.d
        for j,z in enumerate(other.b):
            for x in z:self.push(j,x)
    def atom(self,j,x):
        a=Sketch(self.K)
        for _ in range(1<<j):a.add(x)
        assert a.b==[[] for _ in range(j)]+[[x]] and not a.d
        self.merge(a)
    def state(self):
        assert self.n==sum(len(z)<<j for j,z in enumerate(self.b))
        return self.n,self.d,self.lo,self.hi,self.b

def adversary(K,low):
    T=Sketch(K)
    packets=prod(k-1 for k in K[1:])
    high=0
    for _ in range(packets):
        # Predict the one possible cascade before pushing a level-zero batch.
        for j in range(1,len(K)):
            r=len(T.b[j]) if j<len(T.b) else 0
            assert r<=K[j]-2
            if r+K[j-1]//2<K[j]-1:break
            T.atom(j,low)
            assert len(T.b[j])==r+1
        T.add(low)
        for _ in range(K[0]-1):
            high+=1
            T.add(high)
    hidden=T.n-high
    assert Q(hidden,T.n)==1-prod(1-Q(1,k) for k in K)
    assert all(not z for z in T.b[:len(K)])
    assert all(v>0 for z in T.b for v in z)
    assert hidden==sum(m<<j for j,m in enumerate(T.events[:len(K)]))
    T.add(-3)
    return T.state(),hidden

def check(K):
    x,d=adversary(K,-1)
    y,e=adversary(K,-2)
    assert x==y and d==e
    # Simultaneous saturation of all specified charge terms.
    m=lcm(*(k<<j for j,k in enumerate(K)))
    T=Sketch(K)
    for i in range(m): T.add(i)
    assert T.events[:len(K)]==[m//(k<<j) for j,k in enumerate(K)]
    assert Q(T.d,m)>=sum(Q(1,k) for k in K)
    # Make the first levels full except for one slot each.
    T=Sketch(K)
    a=0
    for j in reversed(range(len(K))):
        for i in range(K[j]-1):
            a+=1
            T.atom(j,a)
    assert list(map(len,T.b))==[k-1 for k in K]
    assert T.n==sum((k-1)<<j for j,k in enumerate(K)) and not T.d
    return x[0]

if __name__=='__main__':
    obs=[check(K) for h in range(1,5) for K in combinations_with_replacement([4,6,8,10,12],h)]
    print('PASS schedules',len(obs),'largest paired example N',max(obs))
    for ks in [(4,4,4),(6,8,10),(8,8,8,8)]:
        s,hidden=adversary(ks,-1)
        print('capacities',ks,'total',s[0],'hidden',hidden,'charge',s[1])
