#!/usr/bin/env bash
# SPDX-License-Identifier: MPL-2.0
# Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
#
# Shows that tools/check-proofs.sh and tools/check-abi-tags.sh can fail. Each case spoils a scratch
# copy of one package and expects a refusal that names the fault.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT; bad=0
fresh() { rm -rf "$work/r"; mkdir -p "$work/r/protocols" "$work/r/tools"; cp "$ROOT"/tools/check-*.sh "$work/r/tools/"; cp -r "$ROOT/protocols/proven-vpn" "$work/r/protocols/"; cd "$work/r"; }
expect() { # <what> <pattern in the output> <command...>
  local what="$1" want="$2" out; shift 2
  if out="$("$@" 2>&1)"; then echo "FAIL accepted: $what"; bad=1
  elif grep -q "$want" <<< "$out"; then echo "ok   refused: $what"
  else echo "FAIL refused for another reason: $what"; sed 's/^/     /' <<< "$out"; bad=1; fi; }
model=protocols/proven-vpn/src/VPNABI/Transitions.idr

fresh; bash tools/check-abi-tags.sh protocols/proven-vpn > /dev/null && bash tools/check-proofs.sh protocols/proven-vpn > /dev/null && echo "ok   the untouched package passes both" || { echo "FAIL the untouched package is refused"; bad=1; }
fresh; printf '\nexport\nunproved : 1 = 2\n' >> $model
expect "a signature with no definition" 'unproved : 1 = 2' bash tools/check-proofs.sh protocols/proven-vpn
fresh; printf '\nexport\nlater : Nat\nlater = ?later_rhs\n' >> $model
expect "a named hole" 'later_rhs' bash tools/check-proofs.sh protocols/proven-vpn
fresh; printf '\nexport\nwrong : 1 = 2\nwrong = Refl\n' >> $model
expect "a false proof" 'does not build' bash tools/check-proofs.sh protocols/proven-vpn
fresh; printf 'module VPNABI.Orphan\n\nexport\nwrong : 1 = 2\nwrong = Refl\n' > protocols/proven-vpn/src/VPNABI/Orphan.idr
expect "a broken file that no package lists" 'file that does not compile' bash tools/check-proofs.sh protocols/proven-vpn
fresh; mkdir empty
expect "a folder with no packages" 'no packages' bash tools/check-proofs.sh empty
fresh; f="$(grep -lE 'enum\(u8\)' protocols/proven-vpn/ffi/zig/src/*.zig | grep -v _gen | head -1)"; n="$(grep -nE '^ +[a-z0-9_]+ = 1,' "$f" | head -1 | cut -d: -f1)"; sed -i "${n}s/= 1,/= 77,/" "$f"
expect "a changed Zig number" 'Zig 77' bash tools/check-abi-tags.sh protocols/proven-vpn
exit "$bad"
