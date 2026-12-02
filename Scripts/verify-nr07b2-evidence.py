#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Exact dependency and named Swift Testing evidence checks for NR07B.2."""
import collections
import json
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
ADAPTER = ROOT / "Adapters/SwiftUIMDRich"
PINS = {
    "swift-gfm": (None, "a0bb812c82225fe2e2d08c3bc2927e1b9f8f7d9b"),
    "swift-katex": ("0.2.1", "0a4b542ae56954bc0ab21c85fe3c3949428cf497"),
    "swift-mermaid": ("0.1.5", "7b5d315c8c3232808f190e85b31b1513508cbe9a"),
}

def require(condition, message):
    if not condition:
        raise SystemExit(message)

def git(path, *args):
    return subprocess.check_output(["git", "-C", str(path), *args], text=True).strip()

def pins(package, expected):
    entries = json.loads((package / "Package.resolved").read_text())["pins"]
    actual = {entry["identity"]: entry for entry in entries}
    require(len(actual) == len(entries) and set(actual) == set(expected), "Unexpected pin closure")
    checkouts = package / ".build/checkouts"
    for identity in sorted(expected):
        version, revision = PINS[identity]
        state = actual[identity]["state"]
        require(state.get("version") == version and state["revision"] == revision,
                "Wrong locked dependency: " + identity)
        found = [p for p in checkouts.iterdir() if p.is_dir() and p.name.lower() == identity]
        require(len(found) == 1, "Missing or duplicate checkout: " + identity)
        require(git(found[0], "rev-parse", "HEAD") == revision, "Wrong checkout HEAD: " + identity)
        require(not git(found[0], "status", "--porcelain", "--untracked-files=no"),
                "Modified dependency: " + identity)
        print(identity, version, revision, "clean")

def inventory(directory):
    names = []
    for path in sorted(directory.rglob("*.swift")):
        names += re.findall(r"@Test(?:\s+@\w+)*\s+func\s+(\w+)\s*\(", path.read_text())
    require(len(names) == len(set(names)), "Duplicate source test identity")
    return set(names)

def tests(directory, logfile, count):
    expected = inventory(directory)
    require(len(expected) == count, f"Unexpected source inventory: {len(expected)} != {count}")
    log = logfile.read_text(errors="strict")
    starts = re.findall(r"◇ Test (\w+)\(\) started\.", log)
    passes = re.findall(r"✔ Test (\w+)\(\) passed after ", log)
    summaries = [int(n) for n in re.findall(r"Test run with (\d+) tests(?: in \d+ suites)? passed", log)]
    require(set(starts) == expected and set(passes) == expected, "Missing/unexpected test identity")
    require(collections.Counter(starts) == collections.Counter(expected) and
            collections.Counter(passes) == collections.Counter(expected), "Duplicate test execution")
    require(sum(summaries) == count, "Test summary count mismatch")
    require(not re.search(r"✘ Test|➜ Test .*skipped", log), "Failed/skipped test")
    print(f"{count} exact methods started and passed; summaries={summaries}")

if __name__ == "__main__":
    mode, scope, *extra = sys.argv[1:]
    require(scope in ("root", "adapter"), "Unknown scope")
    package = ROOT if scope == "root" else ADAPTER
    if mode == "pins":
        pins(package, ["swift-gfm"] if scope == "root" else list(PINS))
    elif mode == "tests":
        tests(package / "Tests", pathlib.Path(extra[0]), 84 if scope == "root" else 5)
    else:
        raise SystemExit("Unknown check mode")
