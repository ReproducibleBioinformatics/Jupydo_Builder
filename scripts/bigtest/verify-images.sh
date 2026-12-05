#!/usr/bin/env bash
# Verifies, image by image, that the software of the ORIGINAL image still works in the
# environment JupyDo builds from it (all modules). For each "<image> <arch>" line of $1:
#   1. build the JupyDo environment (all modules), as the large-scale test does
#   2. inventory of the original image: its Pythons' modules, its Rs' packages, its own
#      programs (probe.sh inventory); a random sample of each (fixed seed), plus every
#      item named like the image's tool
#   3. the same items tried in the original image (its own user) and in the JupyDo
#      environment as the user JupyDo starts (through JupyDo's entrypoint)
#   4. report: items that work in the original but not in JupyDo = problems
# Usage (from the builder folder): scripts/bigtest/verify-images.sh <list of "image arch" lines> <out folder>
set -uo pipefail
LIST="$1"; OUT="$2"; P="$(cd "$(dirname "$0")" && pwd)/probe-image.sh"
mkdir -p "$OUT"
while read -r ref arch; do
  [ -n "$ref" ] || continue
  slug="$(echo "${ref%@*}" | tr '[:upper:]' '[:lower:]' | sed 's#[^a-z0-9_.-]#-#g')"
  d="$OUT/$slug-$arch"; mkdir -p "$d"; tag="jupydo-verify/$slug:$arch"
  echo "=== $ref ($arch) $(date +%H:%M)"
  docker pull -q --platform "linux/$arch" "$ref" >/dev/null 2>&1
  if ! MODULES="apptainer desktop igv rstudio vscode" PLATFORM="linux/$arch" scripts/build-image.sh "$ref" "$tag" > "$d/build.log" 2>&1; then
    echo "BUILD FAILED" | tee "$d/report.txt"; continue
  fi
  grep -E "^(OK|WARN|FAIL) " "$d/build.log" | sort -u > "$d/jupydo-check.txt"
  docker run --rm --platform "linux/$arch" --entrypoint sh -u 0 -v "$P:/probe.sh:ro" "$ref" /probe.sh inventory > "$d/inventory.txt" 2>/dev/null
  tool="$(echo "${ref%@*}" | sed 's#.*/##; s#:.*##' | tr '[:upper:]' '[:lower:]' | sed 's/^python-//')"
  python3 - "$d/inventory.txt" "$tool" > "$d/items.txt" <<'PYEOF'
import random, re, sys, collections
inv = [list(t) for t in dict.fromkeys(tuple(l.split(" ", 2) if l.startswith(("py ", "r ")) else l.split(" ", 1)) for l in open(sys.argv[1]).read().splitlines() if l.strip())]
tool = re.sub(r"[-_.]", "", sys.argv[2])
norm = lambda s: re.sub(r"[-_.]", "", s.lower())
rnd = random.Random(20261205)
groups = collections.defaultdict(list)
for it in inv:
    groups[(it[0], it[1]) if it[0] in ("py", "r") else ("exe",)].append(it)
chosen = []
for key, items in sorted(groups.items()):
    named = [it for it in items if tool and (tool in norm(it[-1]) or norm(it[-1]) in tool) and len(norm(it[-1])) >= 4]
    rest = [it for it in items if it not in named]
    n = 20 if key[0] == "exe" else 25
    chosen += named + rnd.sample(rest, min(n, len(rest)))
for it in chosen: print(" ".join(it))
PYEOF
  docker run --rm --platform "linux/$arch" --entrypoint sh -v "$P:/probe.sh:ro" -v "$d/items.txt:/items.txt:ro" "$ref" /probe.sh run /items.txt > "$d/original.tsv" 2>/dev/null
  docker run --rm --platform "linux/$arch" -e NB_USER=jdtest -e NB_UID=10999 -e NB_GID=100 -v "$P:/probe.sh:ro" -v "$d/items.txt:/items.txt:ro" "$tag" sh /probe.sh run /items.txt > "$d/jupydo.tsv" 2>/dev/null
  python3 - "$d" "$ref" "$arch" > "$d/report.txt" <<'PYEOF'
import sys, collections
d, ref, arch = sys.argv[1:4]
read = lambda f: {l.split("\t")[0]: l.rstrip("\n").split("\t")[1:] for l in open(f) if "\t" in l}
o, j = read(f"{d}/original.tsv"), read(f"{d}/jupydo.tsv")
kinds = collections.Counter(k.split(" ")[0] for k in o)
ok_o = {k for k, v in o.items() if v[0] == "OK"}
broken = sorted(k for k in ok_o if j.get(k, ["MISSING"])[0] != "OK")
changed = sorted(k for k in ok_o if k.startswith("exe") and k not in broken and o[k][1:] != j.get(k, [None, None])[1:])
print(f"{ref} ({arch})")
print(f"  items tried: {len(o)} ({', '.join(f'{n} {k}' for k, n in sorted(kinds.items()))}); working in the original: {len(ok_o)}")
print(f"  working in the original AND in JupyDo (as the JupyDo user): {len(ok_o) - len(broken)}/{len(ok_o)}")
print(f"  already not working in the original (not counted): {len(o) - len(ok_o)}")
for k in broken: print(f"  BROKEN in JupyDo: {k}  -> {j.get(k, ['MISSING', ''])}")
for k in changed: print(f"  different output: {k}: original {o[k][1:]} / JupyDo {j[k][1:]}")
PYEOF
  cat "$d/report.txt"
done < "$LIST"
