#!/usr/bin/env python3
from statistics import median
from pathlib import Path
from collections import defaultdict
from csv import DictReader, DictWriter

def summarize(root):
    data=[]
    for typ in ('bench','sql','uneven'):
        for ver in ('355','430'):
            files=root/(typ+ver+'.csv')
            groups=defaultdict(lambda: defaultdict(list))
            with files.open() as f:
                for row in DictReader(line for line in f if not line.startswith('[')):
                    scenario=(row['spark'],typ,row['kind'],row.get('order','sql'),row['P'],row['N'],row.get('groups','1'),row['A'])
                    groups[scenario][row.get('engine') or row.get('method')].append(row)
            assert len(groups)=={'bench':16,'sql':3,'uneven':1}[typ]
            for key,by in groups.items():
                rec=dict(zip('version suite data order P N groups A'.split(),key))
                assert set(by)=={'spark','rankmerge'}
                for label in ('spark','rankmerge'):
                    trials=by[label]
                    assert len(trials)==5 and {int(t['rep']) for t in trials}==set(range(5))
                    times=[int(t['total_ns' if typ=='bench' else 'elapsed_ns'])/1e6 for t in trials]
                    rec[label+'_ms']=round(median(times),5)
                    rec[label+'_min_ms']=round(min(times),5)
                    rec[label+'_max_ms']=round(max(times),5)
                    rec[label+'_violations']=sum(int(t['violations']) for t in trials)
                    rec[label+'_max_dist']=round(max(float(t['max_rank_distance']) for t in trials),5)
                    for col in ['samples','root_bytes','peak_single_samples','total_leaf_bytes','deficit']:
                        if typ=='bench':
                            assert len({t[col] for t in trials})==1
                            rec[label+'_'+col]=trials[0][col]
                        else:rec[label+'_'+col]=''
                rec['speedup']=round(rec['spark_ms']/rec['rankmerge_ms'],3)
                rec['root_size_ratio']=round(int(rec['spark_root_bytes'])/int(rec['rankmerge_root_bytes']),3) if typ=='bench' else ''
                assert rec['rankmerge_violations']==0
                data.append(rec)
    with (root/'summary.csv').open('w',newline='') as f:
        w=DictWriter(f,fieldnames=list(data[0]))
        w.writeheader()
        w.writerows(data)
    return data
if __name__=='__main__':
    import sys
    for r in summarize(Path(sys.argv[1]) if len(sys.argv)>1 else Path(__file__).resolve().parent/'results'):
        print(*(r[x] for x in 'version suite data order P N A spark_ms rankmerge_ms speedup root_size_ratio'.split()))
