#!/usr/bin/env bash
# Runs Slither on every case contract individually (solc framework, no network) and
# writes one JSON per file to slither/raw/ plus a condensed findings list to slither/findings.txt.
# Usage: ./slither/run-slither.sh   (expects slither + solc 0.8.28 on PATH, e.g. from .venv)
set -uo pipefail
# Note: forge must also be on PATH - crytic-compile reads foundry.toml even with the solc framework.
cd "$(dirname "$0")/.."
mkdir -p slither/raw
: > slither/findings.txt
for f in src/0*/*.sol; do
  n=$(basename "$f" .sol)
  rm -f "slither/raw/$n.json"
  slither "$f" --compile-force-framework solc --json "slither/raw/$n.json" >/dev/null 2>&1
  python3 slither/summarize.py "$f" "slither/raw/$n.json" >> slither/findings.txt
done
cat slither/findings.txt
