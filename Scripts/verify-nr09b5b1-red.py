#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Exact native-only RED: portable target must still be fully green."""
import collections
import importlib.util
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("nr07d", ROOT / "Scripts/verify-nr07d-evidence.py")
checker = importlib.util.module_from_spec(spec)
spec.loader.exec_module(checker)

checker.require(sys.platform == "darwin", "Native RED requires Apple execution")
portable = checker.inventory(ROOT / "Tests/SwiftUIMDCoreTests")
native = checker.inventory(ROOT / "Tests/SwiftUIMDTests")
red = {
    "nr09bNativeReadingFixedMeasureConservesLogicalLengthsAndRefusesInvalidWidth",
    "nr09bNativeReadingNamedMeasureUsesResolvedPostScriptAndOnceScaledAdvance",
    "nr09bNativeReadingGenericMeasureUsesActualIntrinsicZeroAndDisclosesMetricSource",
    "nr09bNativeReadingColumnReflowsQualifiedPaintAtActualConstrainedWidths",
}

checker.require([len(portable), len(native)] == [79, 61] and red <= native,
                "Unexpected B.5b.1 RED source inventory")
log = pathlib.Path(sys.argv[1]).read_text(errors="strict")
parts = re.split(r"(?m)^" + checker.START + r"\s+Test run started\.\s*$", log)
checker.require(len(parts) == 3, "Missing test process; compiler/toolchain failure is HOLD")
groups = [(portable, set()), (native, red)]
for part in parts[1:]:
    starts = re.findall(r"(?m)^" + checker.START + r"\s+Test (\w+)\(\) started\.$", part)
    matches = [(a, b) for a, b in groups if set(starts) == a]
    checker.require(len(matches) == 1 and len(set(starts)) == len(starts), "Unexpected start inventory")
    names, expected_red = matches[0]
    groups.remove(matches[0])
    passes = re.findall(r"(?m)^" + checker.PASS + r"\s+Test (\w+)\(\) passed after ", part)
    fails = re.findall(r"(?m)^\S+\s+Test (\w+)\(\) failed after ", part)
    issues = re.findall(r"(?m)^\S+\s+Test (\w+)\(\) recorded an issue", part)
    checker.require(collections.Counter(passes) == collections.Counter(names - expected_red),
                    "Prior regression or duplicate pass")
    checker.require(collections.Counter(fails) == collections.Counter(expected_red), "Wrong RED failures")
    checker.require(set(issues) == expected_red, "Unexpected issue inventory")
    outcome = "failed" if expected_red else "passed"
    summary = re.findall(r"(?m)^\S+\s+Test run with (\d+) tests?(?: in \d+ suites)? " + outcome, part)
    checker.require(summary == [str(len(names))], "Wrong test process summary")
    checker.require(not re.search(r"(?m)^\S+\s+Test .* skipped", part), "Skipped method")
    print(f"{len(names)} starts, {len(passes)} prior passes, {len(fails)} expected RED failures; exact names")
checker.require(not groups, "Missing target")
