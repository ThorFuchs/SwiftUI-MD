#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Reuse the NR07D verified identity checker, add NR08A/B target inventories."""
import collections
import importlib.util
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("nr07d", ROOT / "Scripts/verify-nr07d-evidence.py")
checker = importlib.util.module_from_spec(spec)
spec.loader.exec_module(checker)
checker.PINS["swift-highlight"] = ("1.1.0", "50b0dcf73cb8c27d0d402f52efa1e294cc3d50ee")
HIGHLIGHT = ROOT / "Adapters/SwiftUIMDHighlight"
PACKAGES = {"root": ROOT, "adapter": checker.ADAPTER, "highlight": HIGHLIGHT}
PINS = {
    "root": ["swift-gfm"],
    "adapter": ["swift-gfm", "swift-katex", "swift-mermaid"],
    "highlight": ["swift-gfm", "swift-highlight"],
}

def tests(scope, log):
    if scope == "root":
        groups = [checker.inventory(ROOT / "Tests" / target) for target in
                  ("SwiftUIMDCoreTests", "SwiftUIMDTests")]
        expected = [48, 41]
    elif scope == "adapter":
        groups = [checker.inventory(checker.ADAPTER / "Tests")]
        expected = [6]
    else:
        groups = [checker.inventory(HIGHLIGHT / "Tests" / target) for target in
                  ("SwiftUIMDHighlightTests", "SwiftUIMDHighlightNativeTests")]
        expected = [4, 1]
    checker.require([len(group) for group in groups] == expected, "Unexpected target test inventory")
    checker.verify_groups(log.read_text(errors="strict"), groups)

def highlight_ios_floors(logfile):
    log = logfile.read_text(errors="strict")
    checker.require("** BUILD SUCCEEDED **" in log, "Missing successful iOS build receipt")
    targets = collections.defaultdict(set)
    for line in log.splitlines():
        if "builtin-Swift-Compilation -- " not in line:
            continue
        module = re.search(r"(?:^|\s)-module-name\s+(\w+)(?:\s|$)", line)
        target = re.search(r"(?:^|\s)-target\s+(arm64|x86_64)-apple-ios(\d+(?:\.\d+)?)-simulator(?:\s|$)", line)
        if module and target:
            targets[module[1]].add((target[1], tuple(map(int, target[2].split(".")))))
    for module in ("SwiftUIMDCore", "SwiftUIMDHighlight", "SwiftHighlight"):
        checker.require(targets[module] == {(a, (18, 0)) for a in ("arm64", "x86_64")},
                        f"Unexpected compiler targets for {module}: {targets[module]}")
        print(module, sorted(targets[module]))
    gfm = targets["SwiftGFM"]
    checker.require({a for a, v in gfm} == {"arm64", "x86_64"} and all(v <= (18, 0) for a, v in gfm),
                    f"Incompatible/missing SwiftGFM targets: {gfm}")
    print("SwiftGFM", sorted(gfm))

if __name__ == "__main__":
    mode, *args = sys.argv[1:]
    if mode == "self-test":
        checker.self_test()
        sys.exit(0)
    scope, *extra = args
    checker.require(scope in PACKAGES, "Unknown scope")
    if mode == "pins":
        checker.pins(PACKAGES[scope], PINS[scope], pathlib.Path(extra[0]) if extra else None)
    elif mode == "tests":
        tests(scope, pathlib.Path(extra[0]))
    elif mode == "ios-floors":
        if scope == "highlight":
            highlight_ios_floors(pathlib.Path(extra[0]))
        else:
            checker.ios_floors(scope, pathlib.Path(extra[0]))
    else:
        raise SystemExit("Unknown check mode")
