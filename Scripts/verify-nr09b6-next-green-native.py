#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Verify new marker and paragraph receipts, retaining exact native PNGs.
Native assertions check actual pixels; independent visual review is still required.
"""
import pathlib
import re
import struct
import sys

def require(ok, reason):
    if not ok:
        raise SystemExit("HOLD: " + reason)

log = pathlib.Path(sys.argv[1]).read_text(errors="strict")
directory = pathlib.Path(sys.argv[2])
expected = {
    "nr09b6b2-disc.png": (16,16),
    "nr09b6b2-circle.png": (16,16),
    "nr09b6b2-square.png": (16,16),
    "nr09b6b2-checked.png": (40,40),
    "nr09b6b2-unchecked.png": (30,30),
}
markers = re.findall(r"(?m)^NR09B6B2_MARKERS checked=(\d+)x(\d+) unchecked=(\d+)x(\d+) interiorInk=(\d+),(\d+)$", log)
require(len(markers) == 1, "missing/duplicate marker receipt")
a,b,c,d,ink,empty = map(int, markers[0])
require((a,b,c,d) == (40,40,30,30) and ink > 8 and empty == 0, "wrong marker pixel receipt")

align = re.findall(r"(?m)^NR09B6B3_ALIGNMENT mode=(\w+) image=(\d+)x(\d+) ink=(\d+),(\d+)$",log)
require(len(align) == 3, "wrong paragraph alignment receipt count")
modes = set()
for mode,w,h,first,last in align:
    require(mode in {"start","center","end"} and mode not in modes, "wrong alignment identity")
    modes.add(mode)
    w,h,first,last = map(int,(w,h,first,last))
    require(w == 440 and h > 0 and 0 <= first <= last < w,"invalid alignment geometry")
    require((first < 16 if mode == "start" else abs(first+last-439) <= 12 if mode == "center" else last > 423),
            "wrong actual ink alignment")
    expected["nr09b6b3-"+mode+".png"] = (w,h)

indent = re.findall(r"(?m)^NR09B6B3_INDENT image=(\d+)x(\d+) deltas=(-?\d+),(-?\d+),(-?\d+)$",log)
require(len(indent) == 1, "wrong first-line indent receipt count")
w,h,a,b,c = map(int,indent[0])
require(w == 440 and h > 0, "wrong indent image geometry")
deltas = (a,b,c)
require(sum(abs(v-40)<=2 for v in deltas)==1 and sum(abs(v)<=2 for v in deltas)==2 and abs(b)<=2,
        "not exactly one end row shifted by 20pt")
expected["nr09b6b3-first-line-indent.png"] = (w,h)
actual = {p.name for pattern in ("nr09b6b2-*.png","nr09b6b3-*.png") for p in directory.glob(pattern)}
require(actual == set(expected), "wrong new PNG inventory")
for name,size in sorted(expected.items()):
    data = (directory/name).read_bytes()
    require(len(data)>=33 and data[:8]==b"\x89PNG\r\n\x1a\n" and data[12:16]==b"IHDR","invalid PNG "+name)
    require(struct.unpack(">II",data[16:24])==size,"PNG receipt mismatch "+name)
    print(name,size)
print("Exact marker/alignment/indent receipts and nine new PNG headers PASS")
