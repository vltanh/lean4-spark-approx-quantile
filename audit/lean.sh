#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
log=$(mktemp)
trap 'rm -f "$log"' EXIT
lake build
lake env lean Audit.lean | tee "$log"
# Fail on missing output or any transitive dependency outside Lean's standard axioms.
python3 - "$log" <<'PY'
from pathlib import Path
import re
import sys

names = re.findall(r'^#print axioms (\S+)', Path("Audit.lean").read_text(), re.M)
out = Path(sys.argv[1]).read_text()
allowed = {"propext", "Classical.choice", "Quot.sound"}
if not names:
    raise SystemExit("No audited declarations")
for name in names:
    key = re.escape("'SparkQuantile." + name + "'")
    if re.search(key + " does not depend on any axioms", out):
        continue
    result = re.search(key + r" depends on axioms:\s*\[([^\]]*)\]", out)
    if not result:
        raise SystemExit(f"Missing axiom report for {name}")
    extra = {a.strip() for a in result[1].split(",")} - allowed
    if extra:
        raise SystemExit(f"Unexpected axiom dependency for {name}: {extra}")
print(f"PASS. Checked {len(names)} declarations and all executable examples.")
PY
