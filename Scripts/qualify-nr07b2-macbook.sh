#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Run from a fresh checkout, on macOS. No mutation of Git refs or publication.
set -u
set -o pipefail
if [ "$#" -ne 1 ]; then
    echo "usage: $0 EXPECTED_CANDIDATE_COMMIT" >&2
    exit 2
fi
ROOT=$(cd "$(dirname "$0")/.." && pwd -P) || exit 2
cd "$ROOT" || exit 2
EXPECTED="$1"
if [ "$(git rev-parse HEAD)" != "$EXPECTED" ] || [ -n "$(git status --porcelain --untracked-files=no)" ]; then
    echo "HOLD: wrong commit or tracked changes; use a fresh exact checkout." >&2
    exit 2
fi
WORK=$(mktemp -d "${TMPDIR:-/tmp}/nr07b2-evidence.XXXXXX") || exit 2
mkdir -p "$WORK/root-native" "$WORK/rich-native" || exit 2
export SWIFTUIMD_NATIVE_EVIDENCE_DIR="$WORK/root-native"
export SWIFTUIMD_RICH_EVIDENCE_DIR="$WORK/rich-native"
STATUS=0
step() {
    local label="$1"
    shift
    echo "=== $label ==="
    "$@" 2>&1 | tee "$WORK/$label.log"
    local rc=$?
    printf '%s=%s\n' "$label" "$rc" >> "$WORK/exit-codes.txt"
    if [ "$rc" -ne 0 ]; then STATUS=1; fi
    return "$rc"
}
{
    date -u
    git log -1 --format='commit=%H%ntree=%T%nparents=%P'
    sw_vers
    uname -m
    xcodebuild -version
    swift --version
    git status --porcelain
} > "$WORK/identity.txt" 2>&1
cp Package.swift "$WORK/root-Package.swift"
cp Adapters/SwiftUIMDRich/Package.swift "$WORK/adapter-Package.swift"
if ! grep -F 'Apple Swift version 6.4.2 ' "$WORK/identity.txt" ||
   ! grep -Fx 'Xcode 27.2' "$WORK/identity.txt"; then
    echo "HOLD: expected Swift 6.4.2 / Xcode 27.2" | tee "$WORK/toolchain-hold.txt"
    STATUS=1
else
    if step root-resolve swift package resolve &&
       step root-pins python3 Scripts/verify-nr07b2-evidence.py pins root; then
        step root-tests swift test
        step root-test-inventory python3 Scripts/verify-nr07b2-evidence.py tests root "$WORK/root-tests.log"
        step root-specimen swift build --product SwiftUIMDSpecimen
        cp Package.resolved "$WORK/root-Package.resolved" || STATUS=1
        step root-post-pins python3 Scripts/verify-nr07b2-evidence.py pins root
    fi
    if step adapter-resolve swift package --package-path Adapters/SwiftUIMDRich resolve &&
       step adapter-pins python3 Scripts/verify-nr07b2-evidence.py pins adapter; then
        step adapter-tests swift test --package-path Adapters/SwiftUIMDRich
        step adapter-test-inventory python3 Scripts/verify-nr07b2-evidence.py tests adapter "$WORK/adapter-tests.log"
        step rich-specimen swift build --package-path Adapters/SwiftUIMDRich --product SwiftUIMDRichSpecimen
        cp Adapters/SwiftUIMDRich/Package.resolved "$WORK/adapter-Package.resolved" || STATUS=1
        step adapter-post-pins python3 Scripts/verify-nr07b2-evidence.py pins adapter
    fi
fi
step tracked-source git diff --exit-code HEAD --
git status --porcelain > "$WORK/final-status.txt"
if [ "$(git rev-parse HEAD)" != "$EXPECTED" ]; then STATUS=1; fi
for name in nr07b2-source-wide.png nr07b2-source-narrow.png nr07b2-inline-math.png nr07b2-inline-fallback.png nr07b2-source-receipt.txt; do
    if [ ! -s "$WORK/rich-native/$name" ]; then
        echo "missing rich evidence: $name" >> "$WORK/missing-evidence.txt"
        STATUS=1
    fi
done
printf 'qualification_exit=%s\n' "$STATUS" >> "$WORK/exit-codes.txt"
if [ "$STATUS" -eq 0 ]; then echo LOCAL_MACOS_PASS > "$WORK/disposition.txt"; else echo LOCAL_MACOS_HOLD_OR_RED > "$WORK/disposition.txt"; fi
python3 - "$WORK" <<'PY'
import hashlib, pathlib, sys
root = pathlib.Path(sys.argv[1])
lines = []
for p in sorted(root.rglob("*")):
    if p.is_file() and p.name != "SHA256SUMS":
        lines.append(f"{hashlib.sha256(p.read_bytes()).hexdigest()}  {p.relative_to(root).as_posix()}")
(root / "SHA256SUMS").write_text("\n".join(lines) + "\n")
PY
if [ "$?" -ne 0 ]; then echo "HOLD: manifest creation failed; evidence at $WORK"; exit 1; fi
DEST="$HOME/Downloads"
mkdir -p "$DEST" || exit 2
NAME="nr07b2-macbook-$(date -u +%Y%m%dT%H%M%SZ)-$(basename "$WORK").tar.gz"
tar -czf "$DEST/$NAME" -C "$WORK" . || exit 2
(cd "$DEST" && shasum -a 256 "$NAME" > "$NAME.sha256") || exit 2
printf '\nReturn package: %s/%s\nHash: %s/%s.sha256\n' "$DEST" "$NAME" "$DEST" "$NAME"
exit "$STATUS"
