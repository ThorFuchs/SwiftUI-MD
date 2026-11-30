#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Check measured homogeneous leading receipts and actual PNG dimensions.

The native tests measure repeated-glyph bands and compare original and
padded renderings. Independently inspect original PNGs before acceptance.
"""
import math
import pathlib
import re
import struct
import sys

def require(condition, reason):
    if not condition:
        raise SystemExit("HOLD: " + reason)

log = pathlib.Path(sys.argv[1]).read_text(errors="strict")
directory = pathlib.Path(sys.argv[2])
receipts = re.findall(
    r"(?m)^NR09B5B2_LEADING mode=(\w+) natural=(\S+) requested=(\S+) extra=(\S+)"
    r" intervals=(\S+),(\S+) image=(\d+)x(\d+) unpadded=(\d+) edge=(\d+),(\d+)$", log)
targets = {"tight": 29.0, "normal": 34.0, "relaxed": 39.0}
require(len(receipts) == len(targets), "expected three leading receipts")
observed = {}
expected_pngs = {}
for mode, natural, requested, extra, first, second, w, h, bare, edge1, edge2 in receipts:
    require(mode in targets and mode not in observed, "unexpected/duplicate leading mode")
    natural, requested, extra, first, second = map(float, (natural, requested, extra, first, second))
    require(all(math.isfinite(v) for v in (natural, requested, extra, first, second)),
            "nonfinite leading metric")
    require(natural > 0 and extra >= 0 and first > 0 and second > 0, "invalid leading metric")
    require(abs(requested - targets[mode]) < 0.001, "incorrect once-scaled baseline target")
    require(abs(extra - max(0, requested - natural)) < 0.001, "incorrect additional spacing")
    effective = max(natural, requested)
    require(abs(first - effective) <= 1.5 and abs(second - effective) <= 1.5,
            "actual repeated-glyph interval outside tolerance")
    w, h, bare, edge1, edge2 = map(int, (w, h, bare, edge1, edge2))
    require(w == 440 and bare > 0 and h - bare == 56, "incorrect padded height")
    require(sorted((edge1, edge2)) == [16, 40], "incorrect opposite edge expansions")
    observed[mode] = (natural, first, second)
    expected_pngs["nr09b5b2-leading-" + mode + ".png"] = (w, h)

require(set(observed) == set(targets), "wrong leading identities")
natural_values = [v[0] for v in observed.values()]
require(max(natural_values) - min(natural_values) < 0.001,
        "inconsistent natural metric for same reference font")
require(observed["tight"][1] < observed["normal"][1] < observed["relaxed"][1],
        "actual leading did not grow monotonically")
require({p.name for p in directory.glob("nr09b5b2-*.png")} == set(expected_pngs),
        "wrong vertical PNG inventory")
for name, size in sorted(expected_pngs.items()):
    data = (directory / name).read_bytes()
    require(len(data) >= 33 and data[:8] == b"\x89PNG\r\n\x1a\n" and data[12:16] == b"IHDR",
            "invalid PNG header: " + name)
    require(struct.unpack(">II", data[16:24]) == size, "PNG/receipt dimension mismatch: " + name)
    print(name, size)
print("3 exact measured leading/padding receipts and 3 native PNG headers PASS")
