#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""NR10.1: deterministic public API listing from a Swift symbol graph.

    public-api.py list  <symbol-graph-dir> <module>            # print listing
    public-api.py check <symbol-graph-dir> <module> <baseline> # exact compare

One line per public symbol: its path and declaration, sorted. Compiler-
synthesized conformance members are omitted. A difference fails `check`;
an intended API change updates the baseline in the same commit.
"""
import difflib
import json
import pathlib
import sys


def listing(directory, module):
    root = pathlib.Path(directory)
    # The module's own graph plus its extension graphs (Module@Other).
    paths = [root / f"{module}.symbols.json"] + sorted(root.glob(f"{module}@*.symbols.json"))
    symbols = []
    for path in paths:
        symbols += json.loads(path.read_text(encoding="utf-8"))["symbols"]
    lines = set()
    for symbol in symbols:
        if "::SYNTHESIZED::" in symbol["identifier"]["precise"]:
            continue
        if symbol.get("accessLevel") not in ("public", "open"):
            continue
        name = ".".join(symbol["pathComponents"])
        declaration = "".join(f["spelling"] for f in symbol.get("declarationFragments", []))
        declaration = " ".join(declaration.split())
        lines.add(f"{name} | {declaration}")
    return sorted(lines)


def main(argv):
    if len(argv) == 3 and argv[0] == "list":
        print("\n".join(listing(argv[1], argv[2])))
        return 0
    if len(argv) == 4 and argv[0] == "check":
        actual = listing(argv[1], argv[2])
        expected = pathlib.Path(argv[3]).read_text(encoding="utf-8").splitlines()
        if actual == expected:
            print(f"{argv[2]}: {len(actual)} public symbols match {argv[3]}")
            return 0
        sys.stdout.writelines(difflib.unified_diff(
            [l + "\n" for l in expected], [l + "\n" for l in actual], argv[3], "actual"))
        print(f"{argv[2]}: public API differs from {argv[3]}", file=sys.stderr)
        return 1
    print(__doc__, file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
