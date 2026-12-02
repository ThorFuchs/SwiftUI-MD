#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Verify actual test execution receipts and nine native PNG dimensions.
Pixel thresholds are asserted in the Swift tests; review original images
separately. Header checks alone do not establish image quality/parity.
"""
import pathlib
import re
import struct
import sys

log = pathlib.Path(sys.argv[1]).read_text(errors="strict")
directory = pathlib.Path(sys.argv[2])
if re.findall(r"(?m)^NR09B4B_SURFACE_PIXELS_PASS$", log) != ["NR09B4B_SURFACE_PIXELS_PASS"]:
    raise SystemExit("HOLD: missing or duplicate surface execution receipt")

expected = {
    "nr09b4b-surface-solid.png": (160, 80),
    "nr09b4b-surface-wide.png": (160, 80),
    "nr09b4b-surface-tall.png": (80, 160),
    "nr09b4b-surface-reverse.png": (160, 80),
    "nr09b4b-surface-diagonal.png": (160, 80),
}
for mode in ("LIGHT", "DARK"):
    receipts = re.findall(r"(?m)^NR09B4B_TEXT_" + mode + r"=(\d+)x(\d+),(\d+)x(\d+)$", log)
    if len(receipts) != 1:
        raise SystemExit("HOLD: missing or duplicate text receipt: " + mode)
    w, h, nw, nh = map(int, receipts[0])
    if (w, nw) != (664, 214) or not 0 < h < nh:
        raise SystemExit("HOLD: invalid native wrap dimensions: " + mode)
    expected["nr09b4b-text-" + mode.lower() + "-wide.png"] = (w, h)
    expected["nr09b4b-text-" + mode.lower() + "-narrow.png"] = (nw, nh)

actual = {p.name for p in directory.glob("nr09b4b-*.png")}
if actual != set(expected):
    raise SystemExit("HOLD: unexpected paint PNG inventory: " + repr(sorted(actual)))
for name, size in sorted(expected.items()):
    data = (directory / name).read_bytes()
    if len(data) < 33 or data[:8] != b"\x89PNG\r\n\x1a\n" or data[12:16] != b"IHDR":
        raise SystemExit("HOLD: invalid PNG header: " + name)
    if struct.unpack(">II", data[16:24]) != size:
        raise SystemExit("HOLD: PNG dimensions differ from receipt: " + name)
    print(name, size)
print("9 exact native paint PNG headers and execution receipts PASS")
