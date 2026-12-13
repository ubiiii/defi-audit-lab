"""Condense one Slither JSON report to 'impact check xN' lines for findings located in that file."""
import json
import os
import sys

path, report = sys.argv[1], sys.argv[2]
order = ["High", "Medium", "Low", "Informational", "Optimization"]
print(f"== {path}")
data = json.load(open(report))
if not data.get("success"):
    print(f"  ERROR {data.get('error')}")
    sys.exit(0)
counts = {}
for r in data["results"].get("detectors", []):
    files = {e["source_mapping"]["filename_relative"] for e in r["elements"] if "source_mapping" in e}
    if not any(os.path.basename(path) == os.path.basename(f) for f in files):
        continue
    key = (r["impact"], r["check"])
    counts[key] = counts.get(key, 0) + 1
for (impact, check), n in sorted(counts.items(), key=lambda kv: (order.index(kv[0][0]), kv[0][1])):
    print(f"  {impact:<13} {check} x{n}")
if not counts:
    print("  (no findings)")
