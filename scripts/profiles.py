"""Exact counts for distinct inputs. All scheduled full compactions are charged."""
from math import ceil, log2
from pathlib import Path
from csv import writer
A=10000
M=1280000
H=1+ceil(log2(M/A))
def schedule(f,j):
    if f=="horizon1B":
        return 2*ceil(A*(1+ceil(log2(10**9/A)))/4)
    if f=="horizon":
        return 2*ceil(A*H/4)
    if f=="quadratic":
        return 2*ceil(A*(j+1)*(j+2)/4)
    if j<6:return 4*A
    r=(j-2).bit_length()-3
    return 2*A*(4<<r)*(r+1)*(r+2)
def measure(f,n):
    j=S=D=sorted_keys=0
    t=n
    while t:
        k=schedule(f,j)
        q,r=divmod(t,k)
        D+=q*(1<<j)
        S+=r
        sorted_keys+=q*k
        t=q*k//2
        j+=1
    assert A*D<=2*n
    return S,D,sorted_keys
if __name__=='__main__':
    with (Path(__file__).parent/'profiles.csv').open('w',newline='') as file:
        w=writer(file)
        w.writerow(['policy','rows','entries','charge','keys_sorted_at_compaction'])
        for f in ['horizon','quadratic','rankmerge']:
            for n in [320000,640000,1000000,1279999,1280000]:
                w.writerow((f,n,*measure(f,n)))
            # Level-zero increments add one item until the next full compaction.
            k=schedule(f,0)
            peak=max((measure(f,n)[0],n) for n in list(range(k-1,M+1,k))+[M])
            print(f,'largest state through',M,'is',peak[0],'at',peak[1])
        for f in ['horizon1B','quadratic','rankmerge']:
            for n in [10000000,100000000,1000000000]:
                w.writerow((f,n,*measure(f,n)))
    assert measure("rankmerge",M)[:2]==(20000,192)
