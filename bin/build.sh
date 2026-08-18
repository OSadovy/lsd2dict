#!/usr/bin/env bash
# Build one dictd database from one Lingvo .lsd, via DSL and dictfmt.
set -euo pipefail
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
LSD_DIR=${LSD_DIR:?set LSD_DIR to the directory holding the .lsd files}
stem=$1; db=$2
mkdir -p "$ROOT/dsl" "$ROOT/build"
[ -f "$ROOT/dsl/$stem.dsl" ] || \
  (cd "$ROOT/lsdreader" && python3 -m lingvoreader.lsdreader \
     -i "$LSD_DIR/$stem.lsd" -o "$ROOT/dsl" >/dev/null)
# The dictionary names itself in the DSL header; fall back to the file name.
name=$(head -c 400 "$ROOT/dsl/$stem.dsl" | iconv -f UTF-16LE -t UTF-8 2>/dev/null \
       | sed -n 's/^\xEF\xBB\xBF\?#NAME\t*"\(.*\)"\r*$/\1/p' | head -1)
[ -n "$name" ] || name=$stem
python3 "$ROOT/bin/dsl2text.py" "$ROOT/dsl/$stem.dsl" -o "$ROOT/build/$db.txt" 2>/dev/null
# --columns 0 keeps dictfmt from rewrapping long definitions, which it would
# otherwise continue in column 0 -- indistinguishable from the next headword.
(cd "$ROOT/build" && dictfmt -f --utf8 --allchars --headword-separator '%%%' \
   --columns 0 --quiet -s "$name" -u "ABBYY Lingvo" "$db" < "$ROOT/build/$db.txt")
rm -f "$ROOT/build/$db.dict.dz" "$ROOT/build/$db.txt"
dictzip "$ROOT/build/$db.dict"
printf '%-24s %-34s %8s\n' "$db" "$name" "$(du -h "$ROOT/build/$db.dict.dz" | cut -f1)"
