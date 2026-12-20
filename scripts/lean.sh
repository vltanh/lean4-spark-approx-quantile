#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
lake build
lake env lean scripts/Audit.lean
python3 scripts/check_sync.py
# Palomar chooses its own external kernels. Use the toolchain binaries for local replay.
python3 - <<'PY'
from pathlib import Path
import json

config = json.loads(Path("Palomar/comparator.json").read_text())
config.pop("enable_nanoda", None)
config["external_kernels"] = {"con-ron": ["con-ron"], "nanoda": ["nanoda_bin"]}
Path(".lake/local-kernels.json").write_text(json.dumps(config))
PY
lake env lake comparator --config=.lake/local-kernels.json
