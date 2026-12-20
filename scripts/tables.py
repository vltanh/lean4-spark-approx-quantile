"""Generate the paper's measured tables without requiring TeX or Spark."""
from pathlib import Path
from csv import DictReader
from collections import defaultdict
from statistics import median
from io import StringIO
root=Path(__file__).resolve().parents[1]
out=root/'docs'/'paper'
results=root/'rankmerge'/'results'
obs=defaultdict(lambda:defaultdict(list))
def rows(file):
    with file.open() as f:
        yield from DictReader(s for s in f if not s.startswith('['))
for suite in ['sql','uneven','bench']:
    for release in ('355','430'):
        for row in rows(results/(suite+release+'.csv')):
            key=(row['spark'],row['kind'],row.get('order','sql'),int(row['P']),int(row['N']),int(row['A']))
            assert int(row['violations'])==0
            obs[key][row.get('engine') or row['method']].append(row)
assert len(obs)==40
for k,g in obs.items():
    assert set(g)=={'spark','rankmerge'}
    for r in g.values():
        assert len(r)==5 and sorted(int(t['rep']) for t in r)==list(range(5))
def stats(key,m):
    q=obs[key][m]
    vals=[int(a.get('elapsed_ns') or a['total_ns'])/1e6 for a in q]
    return median(vals),min(vals),max(vals)
vers=['3.5.5','4.3.0']
def tab(lines,file):
    (out/file).write_text('\n'.join(lines)+'\n')
def line(*vals):return ' & '.join(map(str,vals))+r' \\'
t=[]
wins=0
for i,v in enumerate(vers):
    if i:t.append(r'\midrule')
    for kind,P,N,A,short in [('random',64,320000,10000,'R'),('grouped',16,640000,10000,'G'),('uneven',37,510073,10000,'U'),('few',4,320000,100,'L')]:
        key=(v,kind,'sql',P,N,A)
        a,b=[stats(key,m) for m in ('spark','rankmerge')]
        wins+=a[0]>b[0]
        def cell(c):return f'{c[0]:,.1f} ({c[1]:,.0f}--{c[2]:,.0f})'
        t.append(line(v,short,cell(a),cell(b),f'{a[0]/b[0]:.2f}'))
tab(t,'sqlrows.tex')
assert wins==7
t=[]
labels=['Uniform','Cyclic','Uniform','Uniform','Uniform','Three keys','Ranges','Skew','Uniform','Uniform','Uniform','Uniform','Uniform','Uniform','Uniform','Ranges']
ks=[k for k in obs if k[0]=='4.3.0' and k[2]!='sql']
assert len(ks)==len(labels)
for i,(title,k) in enumerate(zip(labels,ks)):
    _,kind,o,P,N,A=k
    assert kind=={'Uniform':'iid','Cyclic':'cyclic','Three keys':'ties','Ranges':'ranges','Skew':'skew'}[title]
    order={'seq':'F','two':'T','balanced':'B'}[o] if P>1 else '--'
    vals=[]
    for v in vers:
        key=(v,*k[1:])
        for m in ('spark','rankmerge'):
            vals.append(f'{stats(key,m)[0]:,.2f}')
            assert len({row['root_bytes'] for release in vers for row in obs[(release,*k[1:])][m]})==1
    if i in [5,8,12]:t.append(r'\addlinespace[3pt]')
    t.append(line(i+1,title,order,f'{P:,}',f'{N:,}',f'{A:,}',*vals))
tab(t,'jvmrows.tex')
t=[]
for i,k in enumerate(ks):
    def info(m):
        q=obs[k][m]
        for field in ('samples','root_bytes','total_leaf_bytes','deficit'):
            assert len({a[field] for a in q})==1
        return q[0]
    a,b=info('spark'),info('rankmerge')
    assert int(a['root_bytes'])==24*(1+int(a['samples']))
    assert int(b['deficit'])*k[-1]<=2*k[-2]
    if i in [5,8,12]:t.append(r'\addlinespace[3pt]')
    t.append(line(i+1,*[f"{int(q[c]):,}" for c in ['samples','root_bytes','total_leaf_bytes'] for q in [a,b]],f"{int(b['deficit']):,}"))
tab(t,'sizerows.tex')
t=[]
for a in rows(root/'lower'/'spark355.csv'):
    if (a['b'],a['P'],a['data']) in [('50','1024','striped'),('50','1024','separated')]:
        t.append(line('Cyclic' if a['data']=='striped' else 'Ranges',{'chain':'Fold','binary':'Balanced','two-level':'Two levels'}[a['schedule']],*[f"{int(a[f]):,}" for f in ['samples','merge_input_tuples','serialized_bytes']]))
assert len(t)==6
tab(t,'proberows.tex')
print('PASS. Generated 4 tables from 400 measured runs and the stock probe. SQL median wins:',wins)
