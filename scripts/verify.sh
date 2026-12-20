#!/usr/bin/env bash
# Recompute the models and generated tables in a temporary copy.
set -euo pipefail
cd "$(dirname "$0")/.."
TOP="$PWD"
unset PYTHONOPTIMIZE
python3 scripts/figure.py --check
export PYTHONDONTWRITEBYTECODE=1
scratch="${HOME}/.local/state/agent-scratch/spark-quantile"
mkdir -p "$scratch"
tmp=$(mktemp -d -p "$scratch" verify.XXXXXXXX)
(cd rankmerge && sha256sum -c SHA256SUMS)
mkdir -p "$tmp/rankmerge"
cp -R scripts lower "$tmp"
cp -R rankmerge/results rankmerge/summarize.py "$tmp/rankmerge"
(cd docs/priority && python3 verify.py | diff -u checks.txt -)
mkdir -p "$tmp/docs/paper"
cd "$tmp"
python3 lower/verify.py | tee checks.out
# Compare counts and recompute the floating-point tail bound within tolerance.
python3 - <<'PY'
from pathlib import Path
for f in ('scripts/check.txt','lower/checks.txt'):
    a,b=[Path(p).read_text().splitlines() for p in ['checks.out',f]]
    assert a[:-1]==b[:-1] and len(a)==4
    assert a[-1].rsplit(' ',1)[0]==b[-1].rsplit(' ',1)[0]
    assert abs(float(a[-1].split()[-1])-float(b[-1].split()[-1]))<1e-16
PY
python3 scripts/capacity.py | tee capacity.out
diff -u scripts/capacity.txt capacity.out
python3 scripts/profiles.py | tee profiles.out
diff -u scripts/profiles.txt profiles.out
cmp "$TOP/scripts/profiles.csv" scripts/profiles.csv
python3 rankmerge/summarize.py > summary.out
cmp "$TOP/rankmerge/results/summary.csv" rankmerge/results/summary.csv
python3 scripts/tables.py
for f in docs/paper/*rows.tex; do cmp "$TOP/$f" "$f"; done
python3 - "$TOP" <<'PY'
import sys, re, csv
from pathlib import Path
table=(Path(sys.argv[1])/'docs'/'paper'/'experiments.tex').read_text()
with open('scripts/profiles.csv') as f:
    data={(r['policy'],int(r['rows'])):int(r['entries']) for r in csv.DictReader(f)}
for n in (1000000,1279999,1280000,10**7,10**8,10**9):
    title='horizon1B' if n>=10**7 else 'horizon'
    name=f'{n:,}'.replace(',','{,}') if n<10**7 else f'10^{len(str(n))-1}'
    line=' & '.join([f'${name}$']+[f'{data[p,n]:,}' for p in [title,'quadratic','rankmerge']])
    assert line in table,line
print('PASS. Archive checks, summaries and all data tables reproduced.')
PY
