#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Exact measured reading-width receipts and PNG dimensions.

Actual ink, typography, and reflow assertions are made in the native tests.
The return reviewer must also decode and inspect the two original images.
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
named = re.findall(r"(?m)^NR09B5B1_NAMED percent=(\d+) units=(\d+) pointSize=(\S+) zero=(\S+) requested=(\S+)$", log)
generic = re.findall(r"(?m)^NR09B5B1_GENERIC font=(\w+) percent=(\d+) zero=(\S+) rendered=(\S+) requested=(\S+)$", log)
require(len(named) == 9, "expected nine named metric receipts")
require(len(generic) == 6, "expected six generic metric receipts")
named_values = {}
for percent, units, size, zero, requested in named:
    percent, units = int(percent), int(units)
    size, zero, requested = map(float, (size, zero, requested))
    key = (percent, units)
    require(key not in named_values, "duplicate named metric receipt")
    require(all(math.isfinite(v) and v > 0 for v in (size, zero, requested)),
            "invalid named metrics")
    require(abs(size - 20 * percent / 100) < 0.001, "wrong named font scale")
    require(abs(requested - units * zero) < 0.001, "wrong named width")
    named_values[key] = (zero, requested)
require(set(named_values) == {(p, u) for p in (85, 100, 135) for u in (52, 68, 84)},
        "wrong named metric identities")
for p in (85, 100, 135):
    require(max(named_values[p, u][0] for u in (52, 68, 84)) -
            min(named_values[p, u][0] for u in (52, 68, 84)) < 0.001,
            "inconsistent same-size zero advance")
    require(named_values[p, 52][1] < named_values[p, 68][1] < named_values[p, 84][1],
            "named width choices are not monotonic")
require(named_values[85, 68][1] < named_values[100, 68][1] < named_values[135, 68][1],
        "named zoom not monotonic")

generic_values = {}
for font, percent, zero, rendered, requested in generic:
    percent = int(percent)
    zero, rendered, requested = map(float, (zero, rendered, requested))
    key = (font, percent)
    require(key not in generic_values, "duplicate generic metric receipt")
    require(all(math.isfinite(v) and v > 0 for v in (zero, rendered, requested)),
            "invalid generic metrics")
    require(abs(zero - rendered) <= 1.0, "intrinsic width differs from independent probe")
    require(abs(requested - 68 * zero) < 0.001, "wrong generic width")
    generic_values[key] = requested
fonts = ("systemSans", "serif", "monospace")
require(set(generic_values) == {(f, p) for f in fonts for p in (85, 135)},
        "wrong generic metric identities")
for f in fonts:
    require(generic_values[f, 85] < generic_values[f, 135], "generic zoom not monotonic")

column = re.findall(r"(?m)^NR09B5B1_COLUMN=(\d+)x(\d+),(\d+)x(\d+) ink=(\d+),(\d+)$", log)
require(len(column) == 1, "missing/duplicate reading column receipt")
w, h, nw, nh, ink, narrow_ink = map(int, column[0])
require((w, nw) == (640, 214) and 0 < h < nh, "wrong actual column dimensions/reflow")
require(500 < ink <= w * h and 500 < narrow_ink <= nw * nh, "wrong ink receipts")
expected = {
    "nr09b5b1-reading-wide.png": (w, h),
    "nr09b5b1-reading-narrow.png": (nw, nh),
}
require({p.name for p in directory.glob("nr09b5b1-*.png")} == set(expected),
        "wrong reading PNG inventory")
for name, size in sorted(expected.items()):
    data = (directory / name).read_bytes()
    require(len(data) >= 33 and data[:8] == b"\x89PNG\r\n\x1a\n" and data[12:16] == b"IHDR",
            "invalid PNG header: " + name)
    require(struct.unpack(">II", data[16:24]) == size, "PNG/receipt dimension mismatch: " + name)
    print(name, size)
print("9 named, 6 generic, 1 column and 2 native PNG receipts PASS")
