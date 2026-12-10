#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""NR10.5 R0: exact expectations for the package-trait probe.

usage: verify-nr105-r0.py linux|macos|xcode-macos|xcode-ios|costs LOG

- Default traits are on without any consumer configuration.
- `traits: []` compiles no trait and does not fetch the trait-only remote
  dependency; `["Highlighting"]` selects exactly that engine.
- The Apple-only engine is linked on Apple platforms and excluded off them
  by the combined platform and trait condition.
- costs: exactly one measurement line per engine, all fields numeric. The
  numbers are evidence, not gates.
"""
import re
import sys

ALL = {"Highlighting", "AppleEngine"}
EXPECTED = {
    "linux": {
        "ConsumerDefault": (ALL, {"SwiftHighlight"}),
        "ConsumerNone": (set(), set()),
        "ConsumerHighlight": ({"Highlighting"}, {"SwiftHighlight"}),
    },
    "apple": {
        "ConsumerDefault": (ALL, {"SwiftHighlight", "AppleOnlyEngine"}),
        "ConsumerNone": (set(), set()),
        "ConsumerHighlight": ({"Highlighting"}, {"SwiftHighlight"}),
    },
}
FETCH = {"ConsumerDefault": "yes", "ConsumerNone": "no", "ConsumerHighlight": "yes"}


def fail(message):
    raise SystemExit("FAIL: " + message)


def items(value):
    return set(filter(None, value.split(",")))


ENGINES = {"swift-math-engine", "katex", "mermaid"}
NUMBER = r"-?\d+(?:\.\d+)?"
COST = re.compile(rf"^NR105R0_COST engine=(\S+) init_ms={NUMBER} first_ms={NUMBER} warm_ms={NUMBER}"
                  rf" cached_ms={NUMBER} rss_mb={NUMBER} webcontent=\d+->\d+$", re.M)


def costs(text):
    engines = COST.findall(text)
    if sorted(engines) != sorted(ENGINES):
        fail(f"cost lines for {sorted(engines)} != {sorted(ENGINES)}")
    print("NR10.5 R0 costs: one numeric measurement per engine")


def main(mode, path):
    text = open(path, encoding="utf-8").read()
    if mode == "costs":
        return costs(text)
    expected = EXPECTED["linux" if mode == "linux" else "apple"]
    fetched = dict(re.findall(r"^NR105R0_FETCH (\w+) swift-highlight=(yes|no)$", text, re.M))
    if fetched != FETCH:
        fail(f"fetch {fetched} != {FETCH}")
    if mode == "xcode-ios":
        built = {c: items(m) for c, m in re.findall(r"^NR105R0_BUILT (\w+) modules=(\S*)$", text, re.M)}
        want = {c: engines for c, (_, engines) in expected.items()}
        if built != want:
            fail(f"iOS built modules {built} != {want}")
    else:
        seen = {c: (items(t), items(e)) for c, t, e in
                re.findall(r"^NR105R0 (\w+) traits=(\S*) engines=(\S*)$", text, re.M)}
        if seen != expected:
            fail(f"{mode}: {seen} != {expected}")
    print(f"NR10.5 R0 {mode}: default, none and selected traits exact; trait-only dependency fetched only when enabled")


if __name__ == "__main__":
    main(*sys.argv[1:])
