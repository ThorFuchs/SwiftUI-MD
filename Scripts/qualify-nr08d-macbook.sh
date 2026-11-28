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
WORK=$(mktemp -d "${TMPDIR:-/tmp}/nr08d-evidence.XXXXXX") || exit 2
mkdir -p "$WORK/root-native" "$WORK/rich-native" "$WORK/highlight-native" "$WORK/integrated-native" || exit 2
IOSWORK=$(mktemp -d "${TMPDIR:-/tmp}/nr08d-ios.XXXXXX") || exit 2
export SWIFTUIMD_NATIVE_EVIDENCE_DIR="$WORK/root-native"
export SWIFTUIMD_RICH_EVIDENCE_DIR="$WORK/rich-native"
export SWIFTUIMD_HIGHLIGHT_EVIDENCE_DIR="$WORK/highlight-native"
export SWIFTUIMD_INTEGRATED_EVIDENCE_DIR="$WORK/integrated-native"
export PYTHONDONTWRITEBYTECODE=1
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
cp Adapters/SwiftUIMDHighlight/Package.swift "$WORK/highlight-Package.swift"
cp Qualification/NR08D/Package.swift "$WORK/integrated-Package.swift"
if ! grep -F 'Apple Swift version 6.4.2 ' "$WORK/identity.txt" ||
   ! grep -Fx 'Xcode 27.2' "$WORK/identity.txt"; then
    echo "HOLD: expected Swift 6.4.2 / Xcode 27.2" | tee "$WORK/toolchain-hold.txt"
    STATUS=1
else
    step checker-self-test python3 Scripts/verify-nr08d-evidence.py self-test
    if step root-resolve swift package resolve &&
       step root-pins python3 Scripts/verify-nr08d-evidence.py pins root; then
        step root-tests swift test
        step root-test-inventory python3 Scripts/verify-nr08d-evidence.py tests root "$WORK/root-tests.log"
        step root-specimen swift build --product SwiftUIMDSpecimen
        cp Package.resolved "$WORK/root-Package.resolved" || STATUS=1
        step root-post-pins python3 Scripts/verify-nr08d-evidence.py pins root
    fi
    if step adapter-resolve swift package --package-path Adapters/SwiftUIMDRich resolve &&
       step adapter-pins python3 Scripts/verify-nr08d-evidence.py pins adapter; then
        step adapter-tests swift test --package-path Adapters/SwiftUIMDRich
        step adapter-test-inventory python3 Scripts/verify-nr08d-evidence.py tests adapter "$WORK/adapter-tests.log"
        step rich-specimen swift build --package-path Adapters/SwiftUIMDRich --product SwiftUIMDRichSpecimen
        cp Adapters/SwiftUIMDRich/Package.resolved "$WORK/adapter-Package.resolved" || STATUS=1
        step adapter-post-pins python3 Scripts/verify-nr08d-evidence.py pins adapter
    fi
    if step highlight-resolve swift package --package-path Adapters/SwiftUIMDHighlight resolve &&
       step highlight-pins python3 Scripts/verify-nr08d-evidence.py pins highlight; then
        step highlight-tests swift test --package-path Adapters/SwiftUIMDHighlight
        step highlight-test-inventory python3 Scripts/verify-nr08d-evidence.py tests highlight "$WORK/highlight-tests.log"
        step highlight-specimen swift build --package-path Adapters/SwiftUIMDHighlight --product SwiftUIMDHighlightSpecimen
        cp Adapters/SwiftUIMDHighlight/Package.resolved "$WORK/highlight-Package.resolved" || STATUS=1
        step highlight-post-pins python3 Scripts/verify-nr08d-evidence.py pins highlight
    fi
    if step integrated-resolve swift package --package-path Qualification/NR08D resolve &&
       step integrated-pins python3 Scripts/verify-nr08d-evidence.py pins integrated; then
        step integrated-tests swift test --package-path Qualification/NR08D
        step integrated-test-inventory python3 Scripts/verify-nr08d-evidence.py tests integrated "$WORK/integrated-tests.log"
        step integrated-specimen swift build --package-path Qualification/NR08D --product SwiftUIMDIntegratedSpecimen
        step integrated-receipt python3 Scripts/verify-nr08d-evidence.py integrated-receipt "$WORK/integrated-native"
        cp Qualification/NR08D/Package.resolved "$WORK/integrated-Package.resolved" || STATUS=1
        step integrated-post-pins python3 Scripts/verify-nr08d-evidence.py pins integrated
    fi
    ios_build() {
        local scope="$1" dir="$2" scheme="$3"
        (
            cd "$dir" || exit 2
            xcodebuild -scheme "$scheme" -destination 'generic/platform=iOS Simulator' \
                -configuration Debug -derivedDataPath "$IOSWORK/$scope-derived" \
                -clonedSourcePackagesDirPath "$IOSWORK/$scope-packages" \
                CODE_SIGNING_ALLOWED=NO build
        )
    }
    step ios-sdk xcrun --sdk iphonesimulator --show-sdk-version
    if step ios-root-build ios_build root "$ROOT" SwiftUIMD; then
        step ios-root-floor python3 Scripts/verify-nr08d-evidence.py ios-floors root "$WORK/ios-root-build.log"
        step ios-root-pins python3 Scripts/verify-nr08d-evidence.py pins root "$IOSWORK/root-packages/checkouts"
    fi
    if step ios-adapter-build ios_build adapter "$ROOT/Adapters/SwiftUIMDRich" SwiftUIMDRich; then
        step ios-adapter-floor python3 Scripts/verify-nr08d-evidence.py ios-floors adapter "$WORK/ios-adapter-build.log"
        step ios-adapter-pins python3 Scripts/verify-nr08d-evidence.py pins adapter "$IOSWORK/adapter-packages/checkouts"
    fi
    if step ios-highlight-build ios_build highlight "$ROOT/Adapters/SwiftUIMDHighlight" SwiftUIMDHighlight; then
        step ios-highlight-floor python3 Scripts/verify-nr08d-evidence.py ios-floors highlight "$WORK/ios-highlight-build.log"
        step ios-highlight-pins python3 Scripts/verify-nr08d-evidence.py pins highlight "$IOSWORK/highlight-packages/checkouts"
    fi
    if step ios-integrated-build ios_build integrated "$ROOT/Qualification/NR08D" SwiftUIMDIntegratedQualification; then
        step ios-integrated-floor python3 Scripts/verify-nr08d-evidence.py ios-floors integrated "$WORK/ios-integrated-build.log"
        step ios-integrated-pins python3 Scripts/verify-nr08d-evidence.py pins integrated "$IOSWORK/integrated-packages/checkouts"
    fi
fi
step tracked-source git diff --exit-code HEAD --
git status --porcelain > "$WORK/final-status.txt"
if [ "$(git rev-parse HEAD)" != "$EXPECTED" ]; then STATUS=1; fi
for name in nr07b2-source-wide.png nr07b2-source-narrow.png nr07b2-inline-math.png nr07b2-inline-fallback.png nr07b2-source-receipt.txt nr07d-session-light.png nr07d-session-dark.png nr07d-session-narrow.png nr07d-formula-light.png nr07d-formula-dark.png nr07d-session-receipt.txt nr08c-mixed-wide.png nr08c-mixed-narrow.png nr08c-diagram-fit.png nr08c-diagram-natural.png nr08c-diagram-viewport.png nr08c-mixed-receipt.txt; do
    if [ ! -s "$WORK/rich-native/$name" ]; then
        echo "missing rich evidence: $name" >> "$WORK/missing-evidence.txt"
        STATUS=1
    fi
done
for name in nr08b-code-plain.png nr08b-code-light.png nr08b-code-dark.png nr08b-code-narrow.png nr08b-document.png nr08b-highlight-receipt.txt; do
    if [ ! -s "$WORK/highlight-native/$name" ]; then
        echo "missing highlight evidence: $name" >> "$WORK/missing-evidence.txt"
        STATUS=1
    fi
done
for name in nr08c-image-wide.png nr08c-image-narrow.png nr08c-image-inline.png nr08c-image-fallback.png nr08c-image-receipt.txt; do
    if [ ! -s "$WORK/root-native/$name" ]; then
        echo "missing image evidence: $name" >> "$WORK/missing-evidence.txt"
        STATUS=1
    fi
done
for name in nr08d-light-wide.png nr08d-light-narrow.png nr08d-dark-wide.png nr08d-revoked.png nr08d-code.png nr08d-integrated-receipt.txt nr08d-fixture.md; do
    if [ ! -s "$WORK/integrated-native/$name" ]; then
        echo "missing integrated evidence: $name" >> "$WORK/missing-evidence.txt"
        STATUS=1
    fi
done
printf 'qualification_exit=%s\n' "$STATUS" >> "$WORK/exit-codes.txt"
if [ "$STATUS" -eq 0 ]; then echo NR08D_MACOS_AND_IOS_SDK_PASS_PENDING_REVIEW > "$WORK/disposition.txt"; else echo NR08D_HOLD_OR_RED > "$WORK/disposition.txt"; fi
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
NAME="nr08d-macbook-$(date -u +%Y%m%dT%H%M%SZ)-$(basename "$WORK").tar.gz"
tar -czf "$DEST/$NAME" -C "$WORK" . || exit 2
(cd "$DEST" && shasum -a 256 "$NAME" > "$NAME.sha256") || exit 2
printf '\nReturn package: %s/%s\nHash: %s/%s.sha256\n' "$DEST" "$NAME" "$DEST" "$NAME"
printf 'iOS scratch directory (not archived): %s\n' "$IOSWORK"
exit "$STATUS"
