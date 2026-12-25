#!/usr/bin/env bash
# SPDX-License-Identifier: MPL-2.0
# Copyright (c) 2026 Jonathan D.A. Jewell (hyperpolymath) <j.d.a.jewell@open.ac.uk>
#
# Package build/test sweep. Despite the historical filename, this is not a full
# network-service E2E test or cross-language conformance suite. It checks that:
#   - every Idris2 package builds and proves every claim it states
#   - the generated Zig tables are exactly what the Idris2 encoders emit
#   - the hand-written Zig enums carry the same numbers as the Idris2 encoders
#   - the compiled Zig code allows exactly the state changes that the models allow
#   - every Zig test target passes

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
export JOBS="${JOBS:-$(nproc)}"

for tool in idris2 zig; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        echo "ERROR: $tool is required for the package test sweep" >&2
        exit 127
    fi
done

echo "Package build/test sweep (not full E2E/conformance)"
echo "Idris2: $(idris2 --version | head -1)"
echo "Zig: $(zig version)"

echo "==> The proof and tag checks can fail"
bash tests/test-check-tools.sh

echo "==> Idris2: every package, every claim"
bash tools/check-proofs.sh

echo "==> Generated Zig tables against the Idris2 encoders"
mapfile -t generated < <(git ls-files 'protocols/*_abi_gen.zig' 'protocols/proven-epistemic/generated/abi/*.h' 'protocols/proven-radius/generated/abi/*.h')
before="$(sha256sum "${generated[@]}")"
bash tools/gen-abi.sh
if [ "$before" != "$(sha256sum "${generated[@]}")" ]; then
    echo "ERROR: a generated table is not what its encoder emits. Run: bash tools/gen-abi.sh" >&2
    git --no-pager diff --stat -- "${generated[@]}" >&2
    exit 1
fi
echo "${#generated[@]} generated files match their encoders."

echo "==> Hand-written Zig numbers against the Idris2 encoders"
bash tools/check-abi-tags.sh

echo "==> Compiled Zig against the state changes of the models"
bash tools/check-transitions.sh | grep -v "^NOTE"

echo "==> Zig: every test target"
zig_test() {
    local log
    if log="$(cd "$(dirname "$1")" && zig build test --summary all 2>&1)"; then
        echo "ok   $1 $(grep -oE '[0-9]+/[0-9]+ tests passed' <<< "$log" | tail -n 1)"
    else
        echo "FAIL $1"; tail -n 25 <<< "$log" | sed 's/^/     /'; return 1
    fi
}
export -f zig_test
git ls-files 'protocols/*build.zig' 'core/*build.zig' 'connectors/*build.zig' ffi/zig/build.zig \
    | xargs -P "$JOBS" -I{} bash -c 'zig_test "$1"' _ {}

echo "Package tests completed. This does not establish protocol conformance, ABI-wide equivalence, or production readiness."
