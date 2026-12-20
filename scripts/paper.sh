#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../docs/paper"
out=../../.lake/paper
mkdir -p "$out"
for pass in 1 2 3; do
  pdflatex -halt-on-error -interaction=nonstopmode -output-directory="$out" rankmerge_ams.tex
done
if grep -Ei 'undefined references|undefined citations|Overfull|multiply defined' "$out/rankmerge_ams.log"; then
  exit 1
fi
