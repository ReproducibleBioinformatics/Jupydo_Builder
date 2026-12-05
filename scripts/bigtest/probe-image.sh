#!/bin/sh
# Runs INSIDE a container. Two modes:
#   probe.sh inventory        what the image has: its Pythons' modules, its Rs' packages,
#                             its own programs (outside the system folders)
#   probe.sh run <items file> tries every item and prints "<item>\t<OK|FAIL>\t<first line>"
# Items: "py <python> <module>", "r <Rscript> <package>", "exe <program>"
T="${PROBE_TIMEOUT:-120}"
to() { if command -v timeout >/dev/null 2>&1; then timeout "$T" "$@"; else "$@"; fi; }
mode="$1"
if [ "$mode" = inventory ]; then
  # the image's Pythons and Rs (JupyDo's own Python left out)
  for p in /usr/bin/python3 /usr/bin/python /usr/bin/python2 /usr/local/bin/python3 /usr/local/bin/python /opt/conda/bin/python /usr/local/bin/python2 /opt/*/bin/python /opt/*/envs/*/bin/python; do
    [ -x "$p" ] || continue
    case "$p" in /opt/python4Jup/*) continue ;; esac
    to "$p" - <<'PYEOF' 2>/dev/null | sed "s#^#py $p #"
import pkgutil, sys
seen = set()
for m in pkgutil.iter_modules():
    finder, name = m[0], m[1]
    path = getattr(finder, "path", "") or ""
    if ("site-packages" in path or "dist-packages" in path) and not name.startswith("_") and name not in seen \
       and not name.endswith("_tests") and name not in ("test", "tests", "setup", "conftest"):
        seen.add(name); print(name)
PYEOF
  done
  for r in /usr/bin/Rscript /usr/local/bin/Rscript /opt/conda/bin/Rscript /opt/R/*/bin/Rscript /usr/local/lib/R/bin/Rscript; do
    [ -x "$r" ] || continue
    to "$r" -e 'ip <- installed.packages(); cat(rownames(ip)[is.na(ip[, "Priority"])], sep = "\n")' 2>/dev/null | sed "s#^#r $r #"
  done
  # the image's own programs: everything on its PATH outside the system folders
  echo "$PATH" | tr ':' '\n' | while read -r d; do
    case "$d" in ""|/usr/bin|/bin|/usr/sbin|/sbin|/usr/local/sbin|/opt/python4Jup/*) continue ;; esac
    [ -d "$d" ] || continue
    for f in "$d"/*; do [ -f "$f" ] && [ -x "$f" ] && echo "exe $(basename "$f")"; done
  done
  exit 0
fi
if [ "$mode" = run ]; then
  while read -r kind a b; do
    case "$kind" in
      py)  out="$(to "$a" -c "import $b" 2>&1 </dev/null)"; rc=$? ;;
      r)   out="$(to "$a" -e "suppressMessages(suppressWarnings(library($b)))" 2>&1 </dev/null)"; rc=$? ;;
      exe) out="$(to "$a" --version 2>&1 </dev/null | head -3)"; rc=$?
           # many tools print their version and exit non-zero, or only know -h/-v:
           # the test is whether the program STARTS (not "not found", no crash/missing library)
           case "$out" in *"not found"*|*"No such file"*|*"error while loading shared libraries"*|*"Segmentation fault"*|*"cannot execute"*|*"Illegal instruction"*) rc=1 ;; *) rc=0 ;; esac ;;
      *) continue ;;
    esac
    first="$(printf '%s' "$out" | grep -v '^\s*$' | head -1 | cut -c1-120)"
    if [ "$rc" = 0 ]; then st=OK; else st=FAIL; fi
    printf '%s %s %s\t%s\t%s\n' "$kind" "$a" "$b" "$st" "$first"
  done < "$2"
fi
