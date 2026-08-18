#!/usr/bin/env bash
# Emit dictd stanzas in dictionaries.txt order. dictd answers a "*" search in
# config order, so that file decides which dictionaries reply first.
set -euo pipefail
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
target=${1:-/usr/share/dictd}
while read -r stem db; do
  [ -n "${stem:-}" ] || continue
  [ -f "$ROOT/build/$db.dict.dz" ] || { echo "# missing: $db" >&2; continue; }
  printf 'database %s {\n    data  "%s/%s.dict.dz"\n    index "%s/%s.index"\n}\n' \
    "$db" "$target" "$db" "$target" "$db"
done < "$ROOT/dictionaries.txt"
