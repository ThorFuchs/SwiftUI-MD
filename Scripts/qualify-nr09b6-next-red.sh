#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Exact staged RED + earlier native regression; exit zero means expected RED.
set -u
set -o pipefail
[ "$#" -eq 1 ] || { echo "usage: $0 EXPECTED_SHA" >&2; exit 2; }
ROOT=$(cd "$(dirname "$0")/.." && pwd -P) || exit 2
cd "$ROOT" || exit 2
EXPECTED="$1"
[ "$(uname -s)" = Darwin ] &&
[ "$(git rev-parse HEAD)" = "$EXPECTED" ] &&
[ -z "$(git status --porcelain --untracked-files=no)" ] || { echo "HOLD: wrong checkout"; exit 2; }
WORK=$(mktemp -d "${TMPDIR:-/tmp}/nr09b6-next-red-evidence.XXXXXX") || exit 2
export PYTHONDONTWRITEBYTECODE=1
mkdir -p "$WORK/root-native"
export SWIFTUIMD_NATIVE_EVIDENCE_DIR="$WORK/root-native"
STATUS=0
step() {
    local label="$1"
    shift
    "$@" 2>&1 | tee "$WORK/$label.log"
    local rc=$?
    printf '%s=%s\n' "$label" "$rc" >> "$WORK/exit-codes.txt"
    if [ "$rc" -ne 0 ]; then STATUS=1; fi
    return "$rc"
}
{
    date -u
    git log -1 --format='commit=%H%ntree=%T%nparents=%P'
    uname -a
    swift --version
    if [ "$(uname -s)" = Darwin ]; then sw_vers; xcodebuild -version; fi
    git status --porcelain
} > "$WORK/identity.txt" 2>&1
# Validate every referenced helper against this checkout before resolving
# dependencies. Keep the failure in the checksummed qualification return.
if step script-references python3 -c 'import pathlib,re,sys; root=pathlib.Path.cwd(); source=(root/sys.argv[1]).read_text(); helpers=sorted(set(re.findall(r"Scripts/[A-Za-z0-9_.-]+\.(?:py|sh)",source))); missing=[p for p in helpers if not (root/p).is_file()]; print("helper paths:", ", ".join(helpers)); assert not missing, "missing qualification helpers: "+", ".join(missing)' Scripts/qualify-nr09b6-next-red.sh &&
   step toolchain python3 -c 'import re,subprocess; v=subprocess.check_output(["swift","--version"],text=True); m=re.search(r"Swift version (\d+)\.(\d+)",v); assert m and tuple(map(int,m.groups())) >= (6,4), v; print(v)' &&
   step donor-identity python3 Scripts/generate-nr09a-style-contract.py --check &&
   step checker-self-test python3 Scripts/verify-nr09a-evidence.py self-test; then
    if step root-resolve swift package resolve &&
       step root-pins python3 Scripts/verify-nr09a-evidence.py pins root; then
        swift test 2>&1 | tee "$WORK/root-tests.log"
        rc=$?
        printf 'root-tests=%s\n' "$rc" >> "$WORK/exit-codes.txt"
        [ "$rc" -eq 1 ] || STATUS=1
        step root-red-inventory python3 Scripts/verify-nr09b6-next-red.py "$WORK/root-tests.log"
        step native-witness python3 Scripts/verify-nr09b3b-green-native.py "$WORK/root-tests.log" "$WORK/root-native"
        step paint-witness python3 Scripts/verify-nr09b4b-green-native.py "$WORK/root-tests.log" "$WORK/root-native"
        step reading-witness python3 Scripts/verify-nr09b5b1-green-native.py "$WORK/root-tests.log" "$WORK/root-native"
        step vertical-witness python3 Scripts/verify-nr09b5b2-green-native.py "$WORK/root-tests.log" "$WORK/root-native"
        step root-post-pins python3 Scripts/verify-nr09a-evidence.py pins root
        cp Package.resolved "$WORK/root-Package.resolved" || STATUS=1
    fi
    if step witness-resolve swift package --package-path Qualification/NR09A resolve &&
       step witness-pins python3 Scripts/verify-nr09a-evidence.py pins witness; then
        step witness-tests swift test --package-path Qualification/NR09A
        step witness-inventory python3 Scripts/verify-nr09b-context.py witness "$WORK/witness-tests.log"
        step witness-post-pins python3 Scripts/verify-nr09a-evidence.py pins witness
        cp Qualification/NR09A/Package.resolved "$WORK/witness-Package.resolved" || STATUS=1
    fi
fi
step tracked-source git diff --exit-code HEAD --
[ "$(git rev-parse HEAD)" = "$EXPECTED" ] || STATUS=1
git status --porcelain > "$WORK/final-status.txt"
printf 'qualification_exit=%s\n' "$STATUS" >> "$WORK/exit-codes.txt"
if [ "$STATUS" -eq 0 ]; then echo NR09B6_NEXT_RED_OBSERVED_PENDING_REVIEW; else echo NR09B6_NEXT_HOLD; fi > "$WORK/disposition.txt"
python3 - "$WORK" <<'PY'
import hashlib, pathlib, sys
root = pathlib.Path(sys.argv[1])
lines = [f"{hashlib.sha256(p.read_bytes()).hexdigest()}  {p.relative_to(root).as_posix()}"
         for p in sorted(root.rglob("*")) if p.is_file() and p.name != "SHA256SUMS"]
(root / "SHA256SUMS").write_text("\n".join(lines) + "\n")
PY
[ "$?" -eq 0 ] || exit 1
DEST="$HOME/Downloads"
mkdir -p "$DEST" || exit 2
NAME="nr09b6-next-red-$(date -u +%Y%m%dT%H%M%SZ)-$(basename "$WORK").tar.gz"
tar -czf "$DEST/$NAME" -C "$WORK" . || exit 2
(cd "$DEST" && shasum -a 256 "$NAME" > "$NAME.sha256") || exit 2
printf '\nReturn package: %s/%s\n' "$DEST" "$NAME"
exit "$STATUS"
