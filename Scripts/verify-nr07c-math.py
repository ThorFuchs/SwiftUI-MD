#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""NR07C: exact Swift Math Engine custody and math adapter test inventory.

The engine has no release. AGENTS.md admits exactly one owner-approved
revision for the optional Adapters/SwiftUIMDMath package (temporary NR01
exception). Anything else is refused.
"""
import importlib.util
import json
import os
import pathlib
import platform
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("nr07d", ROOT / "Scripts/verify-nr07d-evidence.py")
checker = importlib.util.module_from_spec(spec)
spec.loader.exec_module(checker)

PACKAGE = ROOT / "Adapters/SwiftUIMDMath"
ENGINE = "swift-math-engine"
ENGINE_URL = "https://github.com/thorfuchs/swift-math-engine"
ENGINE_REVISION = "2af331d4d36fa7c80f202a95d049267c105b20c6"
EXPECTED_TESTS = 5

def normalize(url):
    return url.rstrip("/").removesuffix(".git").lower()

def custody():
    major = int(platform.mac_ver()[0].split(".")[0] or 0)
    checker.require(major >= 27, f"Swift Math Engine requires macOS 27; runner is {platform.mac_ver()[0]!r}")
    entries = json.loads((PACKAGE / "Package.resolved").read_text())["pins"]
    actual = {entry["identity"]: entry for entry in entries}
    checker.require(len(actual) == len(entries), "Duplicate pin identity")
    checker.require(ENGINE in actual and "swift-gfm" in actual, "Missing engine or root parser pin")
    engine = actual[ENGINE]
    checker.require(engine["kind"] == "remoteSourceControl" and normalize(engine["location"]) == ENGINE_URL,
                    "Unexpected engine source identity")
    checker.require(engine["state"] == {"revision": ENGINE_REVISION},
                    "Engine is not the exact owner-approved revision")
    checkouts = PACKAGE / ".build/checkouts"
    found = [p for p in checkouts.iterdir() if p.is_dir() and p.name.lower() == ENGINE]
    checker.require(len(found) == 1, "Missing or duplicate engine checkout")
    checker.require(checker.git(found[0], "rev-parse", "HEAD") == ENGINE_REVISION, "Wrong engine checkout HEAD")
    checker.require(not checker.git(found[0], "status", "--porcelain", "--untracked-files=no"),
                    "Modified engine checkout")
    # Same receipt shape as verify-nr09b-producer.py, so the cross-scope
    # comparison of shared identities (swift-gfm) is exact.
    receipt = {identity: {**entry["state"], "location": entry["location"]}
               for identity, entry in sorted(actual.items())}
    evidence = os.environ.get("RUNNER_TEMP")
    if evidence:
        directory = pathlib.Path(evidence) / "swiftuimd-evidence" / "resolved"
        root = directory / "root.json"
        if root.exists():
            gfm = json.loads(root.read_text())["swift-gfm"]
            checker.require(receipt["swift-gfm"] == gfm,
                            "Math adapter resolved another Swift-GFM than the root")
        directory.mkdir(parents=True, exist_ok=True)
        (directory / "math.json").write_text(json.dumps(receipt, sort_keys=True, indent=2) + "\n")
        (directory / "math.Package.resolved").write_bytes((PACKAGE / "Package.resolved").read_bytes())
    for identity, entry in receipt.items():
        print(identity, json.dumps(entry, sort_keys=True))

def tests(logfile, evidence_dir):
    names = checker.inventory(PACKAGE / "Tests")
    checker.require(len(names) == EXPECTED_TESTS, f"Unexpected math test inventory: {len(names)}")
    checker.verify_groups(pathlib.Path(logfile).read_text(errors="strict"), [names])
    png = pathlib.Path(evidence_dir) / "nr07c-engine-math.png"
    checker.require(png.is_file() and png.stat().st_size > 0, "Missing engine math evidence")
    print(len(names), "exact math methods started and passed")

if __name__ == "__main__":
    mode, *extra = sys.argv[1:]
    if mode == "custody":
        custody()
    elif mode == "tests":
        tests(*extra)
    else:
        raise SystemExit("Unknown mode")
