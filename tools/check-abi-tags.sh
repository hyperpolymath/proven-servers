#!/usr/bin/env bash
# SPDX-License-Identifier: MPL-2.0
# Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
#
# Compare the numbers in the Idris2 `...ToTag` encoders with the hand-written Zig enums.
#
#   bash tools/check-abi-tags.sh [package directory...]
#
# Each encoder is paired with the Zig enum in the same package that shares most of its names.
# A name with two different numbers fails. So does an encoder whose names differ from the enum's
# (Zig cannot call something `error`) if the numbers left over do not match either.
# This reads source text. It does not prove that the Zig code behaves like the model, and an
# encoder with no Zig enum is counted, not judged. Packages with a generated table are checked
# more strictly by tools/gen-abi.sh.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
[ $# -gt 0 ] || set -- protocols/*/ core/*/ connectors/*/ not-proven/*/
report="$(for dir in "$@"; do
  dir="${dir%/}"
  mapfile -t files < <(find "$dir" \( -path '*/build/*' -o -path '*/.zig-cache/*' \) -prune -o \( -name '*.idr' -o -path '*/ffi/zig/src/*.zig' \) -type f -print | LC_ALL=C sort)
  [ "${#files[@]}" -gt 0 ] || continue
  LC_ALL=C awk -v pkg="$dir" '
    function norm(s) { s = tolower(s); gsub(/[^a-z0-9]/, "", s); return s }
    function num(s,  i, v) { s = tolower(s); gsub(/[ _]/, "", s); if (s !~ /^0x/) return s + 0
      v = 0; for (i = 3; i <= length(s); i++) v = v * 16 + index("0123456789abcdef", substr(s, i, 1)) - 1; return v }
    FNR == 1 { inside = 0 }
    FILENAME ~ /\.idr$/ && /^[ ]*[a-z][A-Za-z0-9]*ToTag +\(?[A-Z][A-Za-z0-9_]*\)? *= *(0x[0-9A-Fa-f]+|[0-9]+) *(--.*)?$/ {
      split($0, side, "="); split(side[1], word, " "); name = norm(word[2]); sub(/--.*/, "", side[2])
      idris[word[1], name] = num(side[2]); names[word[1]] = names[word[1]] " " name; next }
    FILENAME ~ /\.zig$/ && /const +[A-Za-z0-9_]+ *= *enum *\([a-z0-9_]+\)/ {
      match($0, /const +[A-Za-z0-9_]+/); enum = substr($0, RSTART + 6, RLENGTH - 6); gsub(/ /, "", enum); enums[enum] = 1; inside = 1; next }
    inside && /^ *}/ { inside = 0; next }
    inside && /^ *@?"?[A-Za-z0-9_]+"? *= *(0x[0-9A-Fa-f_]+|[0-9_]+) *,/ {
      split($0, side, "="); value = side[2]; sub(/,.*/, "", value); name = norm(side[1])
      zig[enum, name] = num(value); znames[enum] = znames[enum] " " name }
    END { for (f in names) {
      n = split(names[f], a, " "); best = ""; most = 0
      for (e in enums) { k = 0; for (i = 1; i <= n; i++) if ((e, a[i]) in zig) k++
        if (k > most || (k == most && k > 0 && norm(f) == norm(e) "totag")) { most = k; best = e } }
      if (most * 2 < n) { print "UNPAIRED " pkg " " f " " n; continue }
      bad = ""; split("", left)
      for (i = 1; i <= n; i++) if ((best, a[i]) in zig) { if (zig[best, a[i]] != idris[f, a[i]]) bad = bad " " a[i] "(Idris2 " idris[f, a[i]] ", Zig " zig[best, a[i]] ")" }
        else left[idris[f, a[i]]] = a[i]
      m = split(znames[best], b, " "); for (i = 1; i <= m; i++) if (!((f, b[i]) in idris)) delete left[zig[best, b[i]]]
      for (v in left) bad = bad " " left[v] "(Idris2 " v ", Zig has no such number)"
      print (bad == "" ? "SAME " : "DIFFER ") pkg " " f " " n (bad == "" ? "" : ":" bad) } }' "${files[@]}"
done | LC_ALL=C sort)"
grep '^DIFFER' <<< "$report" || true
awk '$1 == "SAME" { t += $4; e++ } $1 == "UNPAIRED" { u++ } $1 == "DIFFER" { d++ }
     END { printf "%d numbers in %d encoders agree. %d encoders differ. %d have no Zig enum to compare.\n", t, e, d, u; exit (d > 0 || e == 0) }' <<< "$report"
