#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Verify an exact Swift Testing inventory from structured results (NR10.3).

Console output of parallel tests can lose bytes on CI runners, so this reads
the result file instead: `swift test --xunit-output` (`*-swift-testing.xml`)
or Swift Testing ABI v0 event records (JSON lines).

usage: verify-test-results.py [--ios] xunit RESULT.xml MODULE=TESTDIR [MODULE=TESTDIR ...]
       verify-test-results.py [--ios] abi RECORDS.jsonl MODULE=TESTDIR [...]

Every `@Test func` in each TESTDIR must appear exactly once for its MODULE,
passed; no other test, failure, error or skip is admitted. With --ios, code
inside `#if os(macOS)` (up to its `#else`/`#endif`) is not compiled and its
tests are not expected.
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


def compiled(text, ios):
    """Drop `#if os(macOS)` regions for iOS; any other condition is refused."""
    if not ios:
        return text
    kept, stack = [], []
    for line in text.splitlines(keepends=True):
        directive = line.strip()
        if directive.startswith("#if"):
            require(directive == "#if os(macOS)", "unsupported condition: " + directive)
            stack.append(False)
        elif directive.startswith("#else"):
            require(stack, "unbalanced #else")
            stack[-1] = not stack[-1]
        elif directive.startswith("#endif"):
            require(stack, "unbalanced #endif")
            stack.pop()
        elif all(stack):
            kept.append(line)
    require(not stack, "unterminated #if")
    return "".join(kept)


IOS = False


def inventory(directory):
    names = []
    for path in sorted((ROOT / directory).rglob("*.swift")):
        names += re.findall(r"@Test(?:\s+@\w+)*\s+func\s+(\w+)\s*\(", compiled(path.read_text(), IOS))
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


def from_abi(path):
    """Swift Testing ABI v0 JSON records (one per line), as written by
    Qualification/NR10-3/IOSTestRunner.swift."""
    names, status, stray = {}, {}, []
    for line in pathlib.Path(path).read_text().splitlines():
        if not line.strip():
            continue
        record = json.loads(line)
        payload = record.get("payload", {})
        if record.get("kind") == "test" and payload.get("kind") == "function":
            names[payload["id"]] = payload["name"]
        elif record.get("kind") == "event":
            kind, test = payload.get("kind"), payload.get("testID")
            if kind == "issueRecorded" and not payload.get("issue", {}).get("isKnown"):
                if test is None:
                    stray.append(json.dumps(payload.get("issue"))[:300])
                status[test] = "failed"
            elif kind == "testSkipped":
                status.setdefault(test, "skipped")
            elif kind == "testEnded":
                status.setdefault(test, "passed")
    require(not stray, "issues outside any test: " + "; ".join(stray))
    return [(re.split(r"[./]", test, maxsplit=1)[0], name.split("(")[0], status.get(test, "not run"))
            for test, name in names.items()]


def main(argv):
    global IOS
    if argv and argv[0] == "--ios":
        IOS, argv = True, argv[1:]
    mode, path, *specs = argv
    require(mode in ("xunit", "abi") and specs, __doc__)
    results = from_xunit(path) if mode == "xunit" else from_abi(path)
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
