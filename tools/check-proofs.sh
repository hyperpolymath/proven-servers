#!/usr/bin/env bash
# SPDX-License-Identifier: MPL-2.0
# Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
#
# Build every Idris2 package, then ask Idris2 for names that have no proof.
#
#   bash tools/check-proofs.sh                  # protocols core connectors src/abi not-proven
#   bash tools/check-proofs.sh protocols/proven-vpn
#
# The exit code of `idris2 --build` is not enough. It is 0 for a signature with no definition and
# for a `?hole`, so a claim nobody proved passes as if it were proved. The REPL's `:m` lists both,
# for a module and everything it imports. Each package directory is therefore loaded through one
# generated module that imports every .idr file under its source directory, which also catches a
# file that no package mentions. Works in a scratch copy; the tree is left as it was.
# shellcheck disable=SC2016,SC2317,SC2001  # check_dir runs in the shells xargs starts
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"; cd "$ROOT"
command -v idris2 >/dev/null || { echo "check-proofs: idris2 is required" >&2; exit 127; }
[ $# -gt 0 ] || set -- protocols core connectors src/abi not-proven
work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT
export ROOT work

check_dir() {
  local dir="$1" out="$work/log/${1//\//_}" pkg src mods count holes
  mkdir -p "$work/tree/$dir"; cp -r "$ROOT/$dir/." "$work/tree/$dir/"; cd "$work/tree/$dir"; find . -type d -name build -prune -exec rm -rf {} +
  for pkg in *.ipkg; do
    if ! idris2 --build "$pkg" > "$out" 2>&1 || grep -q '^Error' "$out"; then
      echo "FAIL $dir/$pkg does not build"; grep -m1 -A6 '^Error' "$out" | sed 's/^/     /'; return 1; fi
  done
  src="$(sed 's/--.*//' "$pkg" | sed -n 's/.*sourcedir *= *"\([^"]*\)".*/\1/p')"; cd "${src:-.}"
  mods="$(find . -name '*.idr' -not -path '*/build/*' | sed 's#^\./##; s#\.idr$##; s#/#.#g' | grep -vx Main | LC_ALL=C sort)"
  { echo "module AllModulesOfThisPackage"; sed 's/^/import /' <<< "$mods"; } > AllModulesOfThisPackage.idr
  holes="$(printf ':m\n:q\n' | idris2 --no-banner --no-color -p contrib --build-dir "$work/build/$dir" AllModulesOfThisPackage.idr 2>&1)" || true
  count="$(wc -w <<< "$mods")"
  if grep -q '^Error' <<< "$holes"; then echo "FAIL $dir has a file that does not compile"; grep -m1 -A6 '^Error' <<< "$holes" | sed 's/^/     /'; return 1; fi
  if ! grep -q 'No holes' <<< "$holes"; then echo "FAIL $dir states something it does not prove"; grep -A20 -E '[0-9]+ holes?:' <<< "$holes" | grep -v Bye | sed 's/^/     /'; return 1; fi
  echo "ok   $dir ($count modules)"
}
export -f check_dir

mkdir -p "$work/log"
mapfile -t dirs < <(find "$@" -name '*.ipkg' -not -path '*/build/*' -printf '%h\n' | LC_ALL=C sort -u)
[ "${#dirs[@]}" -gt 0 ] || { echo "check-proofs: no packages under: $*" >&2; exit 2; }
echo "$(idris2 --version): ${#dirs[@]} package directories"
failed=0; printf '%s\0' "${dirs[@]}" | xargs -0 -P "${JOBS:-$(nproc)}" -I{} bash -c 'check_dir "$1"' _ {} | tee "$work/report" || failed=1
total="$(grep -c '^ok ' "$work/report" || true)"
[ "$total" -eq "${#dirs[@]}" ] || failed=1
echo "$total of ${#dirs[@]} package directories build, with every stated claim proved."
exit "$failed"
