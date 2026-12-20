"""Independent finite checks of the two proofs. Python 3.10+, no packages.

A witness stores raw positions FOR TESTING ONLY. Numerical states never read it.
The independent one-pass replay uses no calls to the two-state merge procedure.
"""
from itertools import permutations
from math import comb
from random import Random


def threshold(j, B, policy):
    h = 1 << (j.bit_length() - 1)
    r = h.bit_length() - 1
    denom = 2*j*j if policy == 'squares' else h*(r+1)*(r+2)
    return 1 << ((B*denom-1).bit_length())


def reduce_block(xs, ys, j, B, policy):
    assert len(xs) == len(ys)
    z = sorted(xs + ys)
    k = threshold(j, B, policy)
    if len(z) > k:
        assert len(z) == 2*k
        z = z[1::2]
    return tuple(z)


def sequential(seq, B, policy):
    slots = {}
    for x in seq:
        j, v = 0, (x,)
        while j in slots:
            v = reduce_block(slots.pop(j), v, j+1, B, policy)
            j += 1
        slots[j] = v
    return slots


def two_states(L, R, B, policy):
    out = {}
    carry = None
    j = 0
    while j <= max(max(L, default=-1), max(R, default=-1)) or carry:
        inputs = [x for x in (L.get(j), R.get(j), carry) if x is not None]
        carry = None
        if len(inputs) >= 2:
            a, b = inputs[:2]
            carry = reduce_block(a,b,j+1,B,policy)
            inputs = inputs[2:]
        if inputs:
            out[j] = inputs[0]
        j += 1
    return out


def witness(L, R):
    # The raw witness derivation is separate from state computation.
    # Each block is a possible input sequence producing that one root.
    out, pending = {}, ()
    j = 0
    while L or R or pending:
        if j in L and j in R:
            if pending:
                out[j] = pending
            pending = L.pop(j) + R.pop(j)
        elif j in L or j in R:
            part = L.pop(j) if j in L else R.pop(j)
            if pending:
                pending = part + pending
            else:
                out[j] = part
        else:
            if pending:
                out[j] = pending
            pending = ()
        j += 1
    return out


def replay(S, W, B, policy):
    assert all(len(block) == 1 << j for j,block in W.items())
    seq = [x for j in sorted(W, reverse=True) for x in W[j]]
    assert sequential(seq, B, policy) == S
    return seq


def check_cuts(S, seq, B):
    mass = {}
    for j, values in S.items():
        weight, r = divmod(1 << j, len(values))
        assert r == 0
        for x in values:
            mass[x] = mass.get(x,0) + weight
    raw = sorted(seq)
    count, peak = 0, 0
    assert sum(mass.values()) == len(raw) and set(mass) <= set(raw)
    for i,x in enumerate(raw,1):
        if i < len(raw) and raw[i] == x:
            continue
        count += mass.get(x,0)
        assert 0 <= 2*B*(i-count) <= len(raw)
        peak = max(peak, i-count)
    return peak


def shapes(seq):
    if len(seq) == 1:
        yield {0:seq}, {0:seq}
        return
    for i in range(1, len(seq)):
        for l,u in shapes(seq[:i]):
            for r,v in shapes(seq[i:]):
                yield two_states(l,r,2,'squares'), witness(u.copy(),v.copy())


def arbitrary_merges():
    count = 0
    for x in permutations(range(6)):
        for s,w in shapes(x):
            replay(s,w,2,'squares')
            count += 1
    assert count == 30240
    print('Exact replay on every labelled six-leaf tree:',count)
    rng = Random(6347027)
    for policy in ('squares','dyadic'):
        cases = lossy = 0
        for B in (2,4,8):
            for i,n in enumerate((12357,16383,16384,16385,24601,32767)):
                x = list(range(n)) if i%2 else [rng.randrange(1000) for _ in range(n)]
                rng.shuffle(x)
                boundaries = sorted([0]+rng.sample(range(1,n),40)+[n])
                parts = []
                for a,b in zip(boundaries,boundaries[1:]):
                    seq = tuple(x[a:b])
                    s = sequential(seq,B,policy)
                    w = {}
                    pos = 0
                    for j in sorted(s,reverse=True):
                        w[j] = seq[pos:pos+(1<<j)]
                        pos += 1 << j
                    parts.append((s,w))
                while len(parts)>1:
                    l,u = parts.pop(rng.randrange(len(parts)))
                    r,v = parts.pop(rng.randrange(len(parts)))
                    parts.append((two_states(l,r,B,policy),witness(u,v)))
                s,w = parts[0]
                replayed = replay(s,w,B,policy)
                assert sorted(x) == sorted(replayed)
                lossy += check_cuts(s,x,B) > 0
                cases += 1
        assert cases == lossy == 18
        print(policy, 'lossy trees with exact replay and all prefix checks:',lossy)


def fixed_parity(m,h):
    def make(k,d):
        if d == 0:
            return [0]*k+[1]*(m-k)
        return make(k,d-1)+make(min(m,k+1),d-1)
    labels = make(0,h)
    # Distinct integers strictly below or above zero in every position.
    raw = [i-len(labels) if v==0 else i+1 for i,v in enumerate(labels)]
    rows = [raw[i:i+m] for i in range(0,len(raw),m)]
    for _ in range(h):
        rows = [sorted(x+y)[1::2] for x,y in zip(rows[::2],rows[1::2])]
    assert len(rows)==1 and len(rows[0])==m and min(rows[0])>0
    low = sum(x<0 for x in raw)
    assert low == sum(comb(h,i)*min(m,i) for i in range(h+1))
    return low,len(labels)


if __name__ == '__main__':
    arbitrary_merges()
    for m in (1,2,3,4,5,8):
        for h in range(13):
            fixed_parity(m,h)
    print('Fixed-parity recurrence checked on 78 instances.')
    for m,h in [(4,8),(4,12)]:
        l,n = fixed_parity(m,h)
        print('m =',m,'h =',h,'raw lows =',l,'of',n,'retained lows = 0')
