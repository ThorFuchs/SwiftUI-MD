#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Verify an exact Swift Testing inventory from structured results (NR10.3).

Console output of parallel tests can lose bytes on CI runners, so this reads
the result file instead: `swift test --xunit-output` (`*-swift-testing.xml`)
or an Xcode result bundle summary exported as JSON test nodes.

usage: verify-test-results.py xunit RESULT.xml MODULE=TESTDIR [MODULE=TESTDIR ...]
       verify-test-results.py xcresult TESTS.json MODULE=TESTDIR [...]

Every `@Test func` in each TESTDIR must appear exactly once for its MODULE,
passed; no other test, failure, error or skip is admitted.
"""
import collections
import json
import pathlib
import re
import sys
import xml.etree.ElementTree as ET

ROOT = pathlib.Path(__file__).resolve().parents[1]


def require(condition, message):
    if not condition:
        raise SystemExit("FAIL: " + message)


def inventory(directory):
    names = []
    for path in sorted((ROOT / directory).rglob("*.swift")):
        names += re.findall(r"@Test(?:\s+@\w+)*\s+func\s+(\w+)\s*\(", path.read_text())
    require(names, f"no @Test functions in {directory}")
    require(len(names) == len(set(names)), f"duplicate test names in {directory}")
    return set(names)


def from_xunit(path):
    root = ET.parse(path).getroot()
    results = []
    for case in root.iter("testcase"):
        module = case.get("classname", "").split(".")[0]
        name = case.get("name", "").split("(")[0]
        failed = case.find("failure") is not None or case.find("error") is not None
        skipped = case.find("skipped") is not None
        results.append((module, name, "failed" if failed else "skipped" if skipped else "passed"))
    return results


def from_xcresult(path):
    results = []

    def walk(node, module):
        kind = node.get("nodeType")
        if kind == "Unit test bundle":
            module = node.get("name", "").removesuffix(".xctest")
        if kind == "Test Case":
            name = node.get("name", "").split("(")[0]
            results.append((module, name, node.get("result", "").lower()))
        for child in node.get("children", []):
            walk(child, module)

    for node in json.loads(pathlib.Path(path).read_text()).get("testNodes", []):
        walk(node, None)
    return results


def main(argv):
    mode, path, *specs = argv
    require(mode in ("xunit", "xcresult") and specs, __doc__)
    results = from_xunit(path) if mode == "xunit" else from_xcresult(path)
    counted = collections.Counter((m, n) for m, n, _ in results)
    require(all(c == 1 for c in counted.values()), "duplicate result entries")
    bad = sorted(f"{m}.{n}: {r}" for m, n, r in results if r != "passed")
    require(not bad, "not passed: " + ", ".join(bad))
    expected = set()
    for spec in specs:
        module, directory = spec.split("=", 1)
        names = inventory(directory)
        expected |= {(module, n) for n in names}
        print(f"{module}: {len(names)} source tests")
    actual = set(counted)
    missing, extra = sorted(expected - actual), sorted(actual - expected)
    require(not missing, "missing results: " + ", ".join(f"{m}.{n}" for m, n in missing))
    require(not extra, "unexpected results: " + ", ".join(f"{m}.{n}" for m, n in extra))
    print(f"{len(actual)} exact tests passed")


if __name__ == "__main__":
    main(sys.argv[1:])
