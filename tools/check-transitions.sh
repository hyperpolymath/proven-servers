#!/usr/bin/env bash
# SPDX-License-Identifier: MPL-2.0
# Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
#
# Do the compiled Zig servers allow exactly the state changes that the Idris2 models allow?
#
#   bash tools/check-transitions.sh [package directory...]
#
# Idris2 side: every `data R : S -> T -> Type` whose constructors name two states (or a state and an
# operation), with the numbers taken from the `...ToTag` encoders of S and T. Zig side: every exported
# `..._transition(u8, u8) u8` question is compiled and asked about all 65,536 pairs of numbers.
# Within a package, a model is paired with the question that gives the same answers; if none does,
# with the nearest one, and every difference is printed.
#
# A change that needs evidence counts as allowed. A model over anything but plain states (a trail of
# steps, for example) or whose states have no number is counted, not judged.
# This covers which changes are allowed. It does not cover what a server does during a change.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
command -v zig >/dev/null || { echo "check-transitions: zig is required" >&2; exit 127; }
[ $# -gt 0 ] || set -- protocols/*/ core/*/ connectors/*/ not-proven/*/
work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT

# --- Zig: one program that asks every question ----------------------------------------------------
modules=(); n=0; : > "$work/asks"
for dir in "$@"; do
  dir="${dir%/}"
  while IFS= read -r file; do
    mapfile -t asks < <(grep -oE '^pub export fn [a-z0-9_]*can_[a-z0-9_]*transition\([a-z_]+: u8, [a-z_]+: u8\) callconv\(\.c\) u8' "$file" | sed -E 's/^pub export fn ([a-z0-9_]+).*/\1/')
    [ "${#asks[@]}" -gt 0 ] || continue
    n=$((n + 1)); modules+=(--dep "m$n"); printf '%s\n' "$PWD/$file" > "$work/m$n"
    for ask in "${asks[@]}"; do printf '    try ask(out, "%s", "%s", @import("m%d").%s);\n' "$dir" "$ask" "$n" "$ask" >> "$work/asks"; done
  done < <(find "$dir" -path '*/ffi/zig/src/*.zig' -not -path '*/.zig-cache/*' | LC_ALL=C sort)
done
[ "$n" -gt 0 ] || { echo "check-transitions: no Zig transition question under: $*" >&2; exit 2; }
{ cat <<'ZIG'
const std = @import("std");
fn ask(out: *std.Io.Writer, dir: []const u8, name: []const u8, comptime question: anytype) !void {
    try out.print("ASK {s} {s}\n", .{ dir, name });
    for (0..256) |a| for (0..256) |b| {
        if (question(@intCast(a), @intCast(b)) != 0) try out.print("ZIG {s} {s} {d}>{d}\n", .{ dir, name, a, b });
    };
}
pub fn main() !void {
    var buffer: [4096]u8 = undefined;
    var writer = std.fs.File.stdout().writer(&buffer);
    const out = &writer.interface;
ZIG
  cat "$work/asks"; printf '    try out.flush();\n}\n'; } > "$work/ask.zig"
declarations=(); for i in $(seq 1 "$n"); do declarations+=(--dep ps_connector "-Mm$i=$(cat "$work/m$i")"); done
zig build-exe -lc "${modules[@]}" "-Mroot=$work/ask.zig" "${declarations[@]}" "-Mps_connector=ffi/zig/connector/ps_connector.zig" -femit-bin="$work/ask" --cache-dir "$work/cache" >&2
"$work/ask" > "$work/facts"

# --- Idris2: the pairs each model allows ----------------------------------------------------------
for dir in "$@"; do
  dir="${dir%/}"
  mapfile -t files < <(find "$dir" -name '*.idr' -not -path '*/build/*' | LC_ALL=C sort)
  [ "${#files[@]}" -gt 0 ] || continue
  LC_ALL=C awk -v pkg="$dir" '
    # Judge one constructor, given on one line without its comments.
    function constructor(text,  word, k) {
      if (text == "") return
      sub(/^[^:]*: */, "", text); sub(/.*[-=]> */, "", text); k = split(text, word, /[ ()]+/)
      while (k > 0 && word[k] == "") k--
      if (word[k - 2] == rel && word[k - 1] ~ /^[A-Z]/ && word[k] ~ /^[A-Z]/) pairs[rel] = pairs[rel] " " word[k - 1] ">" word[k]
      else unread[rel] = 1 }
    FNR == 1 { constructor(held); held = ""; rel = "" }
    { line = $0; sub(/ *(--|\|\|\|).*/, "", line) }
    line ~ /^[a-z][A-Za-z0-9_]*ToTag +\(?[A-Z][A-Za-z0-9_.]*\)? *= *[0-9]+ *(;|$)/ {
      c = split(line, clause, /; */); for (i = 1; i <= c; i++) { split(clause[i], w, /[ ()=]+/); number[w[1], w[2]] = w[3] }; next }
    line ~ /^[a-z][A-Za-z0-9_]*ToTag *: *[A-Z][A-Za-z0-9_]* *-> *Bits8 *$/ {
      split(line, w, /[ :>-]+/); encoders[w[2]] = encoders[w[2]] " " w[1]; next }
    line ~ /^data [A-Z][A-Za-z0-9_]* *: *[A-Z][A-Za-z0-9_]* *-> *[A-Z][A-Za-z0-9_]* *-> *Type *where *$/ {
      constructor(held); held = ""; split(line, w, /[ :>-]+/); rel = ""
      rel = w[2]; state[rel] = w[3]; other[rel] = w[4]; next }
    rel != "" && line ~ /^[^ ]/ { constructor(held); held = ""; rel = ""; next }
    rel != "" && line ~ /^  [A-Z][A-Za-z0-9_]* *:/ { constructor(held); held = line; next }
    rel != "" && line ~ /[^ ]/ { held = held " " line }
    # The encoder of type t that has a number for the k-th name of every pair of model r.
    function encoder(t, r, k,  p, e, s, m, c, i, j, good) {
      m = split(pairs[r], p, " "); c = split(encoders[t], e, " ")
      for (i = 1; i <= c; i++) { good = 1
        for (j = 1; j <= m; j++) { split(p[j], s, ">"); if (!((e[i], s[k]) in number)) good = 0 }
        if (good) return e[i] }
      return "" }
    END { constructor(held)
      for (r in state) { if (pairs[r] == "" && !(r in unread)) continue
        if (r in unread) { print "UNREAD " pkg " " r; continue }
        from = encoder(state[r], r, 1); to = encoder(other[r], r, 2)
        if (from == "" || to == "") { if (state[r] == other[r]) print "UNNUMBERED " pkg " " r; continue }
        print "MODEL " pkg " " r
        m = split(pairs[r], p, " ")
        for (j = 1; j <= m; j++) { split(p[j], s, ">"); print "IDRIS " pkg " " r " " number[from, s[1]] ">" number[to, s[2]] " " s[1] "->" s[2] } } }' "${files[@]}" >> "$work/facts"
done

# --- Compare --------------------------------------------------------------------------------------
LC_ALL=C awk '
  $1 == "ASK" { asks[$2] = asks[$2] " " $3; count_asks++ }
  $1 == "ZIG" { zig[$2, $3, $4] = 1; zn[$2, $3]++; zl[$2, $3] = zl[$2, $3] " " $4 }
  $1 == "MODEL" { models[$2] = models[$2] " " $3; count_models++ }
  $1 == "IDRIS" { if (!(($2, $3, $4) in idris)) { idris[$2, $3, $4] = $5; in_[$2, $3]++; il[$2, $3] = il[$2, $3] " " $4 } }
  $1 == "UNREAD" || $1 == "UNNUMBERED" { skipped++; skip = skip " " $1 ":" $2 "/" $3 }
  END {
    for (pkg in models) { m = split(models[pkg], r, " "); a = split(asks[pkg], q, " ")
      for (pass = 1; pass <= 2; pass++) for (i = 1; i <= m; i++) { if ((pkg, r[i]) in matched) continue
        k = split(il[pkg, r[i]], p, " "); best = ""; most = 0
        for (j = 1; j <= a; j++) { if ((pkg, q[j]) in used) continue
          both = 0; for (x = 1; x <= k; x++) if ((pkg, q[j], p[x]) in zig) both++
          union = k + zn[pkg, q[j]] - both; near = union ? both / union : 0
          if (near > most) { most = near; best = q[j] } }
        if (pass == 1 && most < 1) continue
        if (best == "" || most < 0.4) { alone++; print "NOTE " pkg " " r[i] " has no Zig question like it"; continue }
        matched[pkg, r[i]] = 1; used[pkg, best] = 1
        if (most == 1) { same++; total += k; continue }
        differ++; text = ""
        for (x = 1; x <= k; x++) if (!((pkg, best, p[x]) in zig)) text = text "\n     only the model allows " idris[pkg, r[i], p[x]] " (" p[x] ")"
        z = split(zl[pkg, best], y, " "); for (x = 1; x <= z; x++) if (!((pkg, r[i], y[x]) in idris)) text = text "\n     only Zig allows " y[x]
        print "DIFFER " pkg ": " r[i] " and " best text } }
    printf "%d models agree with the Zig code on all 65,536 pairs (%d changes allowed). %d differ. %d models have no Zig question, %d are no plain tables (runs, trails). %d Zig questions have no model.\n", same, total, differ, alone, skipped, count_asks - same - differ
    for (pkg in asks) { a = split(asks[pkg], q, " "); for (j = 1; j <= a; j++) if (!((pkg, q[j]) in used)) print "NOTE " pkg " Zig question without a model: " q[j] }
    if (skipped) print "NOTE no plain table:" skip
    exit (differ > 0 || same == 0) }' "$work/facts" | LC_ALL=C sort -s -k1,1
