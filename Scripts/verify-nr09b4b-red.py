#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Require the exact previous passes and new expected RED failures."""
import collections
import importlib.util
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("nr07d", ROOT / "Scripts/verify-nr07d-evidence.py")
checker = importlib.util.module_from_spec(spec)
spec.loader.exec_module(checker)
portable = ROOT / "Tests/SwiftUIMDCoreTests"
native = ROOT / "Tests/SwiftUIMDTests"
groups = [(checker.inventory(portable), {
    "nr09bNativePaintDecorationRetainsAncestorCoverageAndStructuralStrike",
    "nr09bNativePaintGradientAxisPreservesCardinalDirectionAndPeriodicity",
    "nr09bNativePaintGradientAxisUsesActualAspectRatioAndRejectsInvalidGeometry",
})]
if sys.platform == "darwin":
    groups.append((checker.inventory(native), {
        "nr09bNativePaintUsesContextualColorsDecorationAndQualifiedFonts",
        "nr09bNativePaintInlineSolidGradientAndLegacyFallbackAreExplicit",
        "nr09bNativePaintKeepsExplicitAttachmentBindingsAndRefusesForeignContext",
        "nr09bNativePaintSurfacePixelsPreserveSolidAndGradientOrientation",
        "nr09bNativePaintActualTextPixelsInLightAndDarkModes",
    }))
checker.require([len(all_names) for all_names, _ in groups] == ([75, 57] if sys.platform == "darwin" else [75]),
                "Unexpected B.4b RED source inventory")
log = pathlib.Path(sys.argv[1]).read_text(errors="strict")
parts = re.split(r"(?m)^" + checker.START + r"\s+Test run started\.\s*$", log)
checker.require(len(parts) == len(groups) + 1, "Missing test process; compiler/toolchain failure is HOLD")
for part in parts[1:]:
    starts = re.findall(r"(?m)^" + checker.START + r"\s+Test (\w+)\(\) started\.$", part)
    matches = [(a, b) for a, b in groups if set(starts) == a]
    checker.require(len(matches) == 1 and len(set(starts)) == len(starts), "Unexpected start inventory")
    all_names, red = matches[0]
    groups.remove(matches[0])
    passes = re.findall(r"(?m)^" + checker.PASS + r"\s+Test (\w+)\(\) passed after ", part)
    fails = re.findall(r"(?m)^\S+\s+Test (\w+)\(\) failed after ", part)
    issues = re.findall(r"(?m)^\S+\s+Test (\w+)\(\) recorded an issue", part)
    summary = re.findall(r"(?m)^\S+\s+Test run with (\d+) tests?(?: in \d+ suites)? failed", part)
    checker.require(collections.Counter(passes) == collections.Counter(all_names - red), "Prior regression or duplicate pass")
    checker.require(collections.Counter(fails) == collections.Counter(red), "Wrong RED failures")
    checker.require(set(issues) == red and summary == [str(len(all_names))], "Missing named RED issues/summary")
    print(f"{len(all_names)} starts, {len(passes)} prior passes, {len(fails)} expected RED failures; exact names")
checker.require(not groups, "Missing target")
