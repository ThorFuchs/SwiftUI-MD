#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Exact staged B.6 follow-up RED: match all named methods on each platform."""
import collections
import importlib.util
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("nr07d", ROOT / "Scripts/verify-nr07d-evidence.py")
checker = importlib.util.module_from_spec(spec)
spec.loader.exec_module(checker)

portable_red = {
    "nr09bTableGeometryRetainsActualColumnsRowsCellsAndInlineIdentity",
    "nr09bTableGeometryRetainsOddRowGradientAndIndependentCellLayers",
    "nr09bTableGeometryFixedLengthAndProfileGuardsConserveLegacyScope",
    "nr09bMarkerLabelsConserveOrderedOrdinalDelimiterAndBoundedCounterFormats",
    "nr09bMarkerLabelsRetainBulletKindAndRefuseCrossKindRequests",
    "nr09bParagraphHorizontalGeometryPreservesExplicitAndDefaultIndentAndAlignment",
    "nr09bParagraphHorizontalGeometryDirectListOverridesDoNotEraseNestedQuoteRequests",
}
native_red = {
    "nr09bNativeMarkersConserveTaskStateCounterAndQualifiedFontRequests",
    "nr09bNativeMarkersRenderDistinctBulletShapesAndReadOnlyTaskPixels",
    "nr09bNativeParagraphAlignmentMovesActualInkAndDisclosesJustification",
    "nr09bNativeParagraphFirstLineIndentMovesOnlyFirstLineAndPreservesSource",
}

portable = checker.inventory(ROOT / "Tests/SwiftUIMDCoreTests")
checker.require(len(portable) == 90 and portable_red <= portable, "Unexpected staged portable inventory")
groups = [(portable, portable_red)]
if sys.platform == "darwin":
    native = checker.inventory(ROOT / "Tests/SwiftUIMDTests")
    checker.require(len(native) == 69 and native_red <= native, "Unexpected staged native inventory")
    groups.append((native, native_red))
log = pathlib.Path(sys.argv[1]).read_text(errors="strict")
parts = re.split(r"(?m)^" + checker.START + r"\s+Test run started\.\s*$", log)
checker.require(len(parts) == len(groups) + 1, "Missing test process; compile/toolchain failure is HOLD")
for part in parts[1:]:
    starts = re.findall(r"(?m)^" + checker.START + r"\s+Test (\w+)\(\) started\.$", part)
    matches = [(a, b) for a, b in groups if set(starts) == a]
    checker.require(len(matches) == 1 and len(set(starts)) == len(starts), "Unexpected start inventory")
    names, red = matches[0]
    groups.remove(matches[0])
    passes = re.findall(r"(?m)^" + checker.PASS + r"\s+Test (\w+)\(\) passed after ", part)
    fails = re.findall(r"(?m)^\S+\s+Test (\w+)\(\) failed after ", part)
    issues = re.findall(r"(?m)^\S+\s+Test (\w+)\(\) recorded an issue", part)
    summary = re.findall(r"(?m)^\S+\s+Test run with (\d+) tests?(?: in \d+ suites)? failed", part)
    checker.require(collections.Counter(passes) == collections.Counter(names - red), "Prior regression or duplicate pass")
    checker.require(collections.Counter(fails) == collections.Counter(red), "Wrong RED failures")
    checker.require(set(issues) == red and summary == [str(len(names))], "Wrong RED issue inventory/summary")
    checker.require(not re.search(r"(?m)^\S+\s+Test .* skipped", part), "Skipped method")
    print(f"{len(names)} starts, {len(passes)} prior passes, {len(fails)} expected RED failures; exact names")
checker.require(not groups, "Missing target")
