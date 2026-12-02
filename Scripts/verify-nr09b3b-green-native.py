#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
import pathlib
import re
import struct
import sys

log = pathlib.Path(sys.argv[1]).read_text(errors="strict")
directory = pathlib.Path(sys.argv[2])
verified = re.findall(r"(?m)^NR09B3B_NAMED_FAMILIES_VERIFIED=(\d+)$", log)
if len(verified) != 1 or not 1 <= int(verified[0]) <= 6:
    raise SystemExit("HOLD: missing named family execution receipt")
receipt = (directory / "nr09b3b-layout.txt").read_text(errors="strict")
match = re.fullmatch(r"wide=(\d+)x(\d+)\nnarrow=(\d+)x(\d+)\nink=true\n", receipt)
if not match:
    raise SystemExit("HOLD: missing native layout receipt")
w, h, nw, nh = map(int, match.groups())
if (w, nw) != (664, 214) or not 0 < h < nh:
    raise SystemExit("HOLD: inconsistent wrap dimensions")
for name, expected in [("wide", (w, h)), ("narrow", (nw, nh))]:
    data = (directory / ("nr09b3b-" + name + ".png")).read_bytes()
    if len(data) < 33 or data[:8] != b"\x89PNG\r\n\x1a\n" or data[12:16] != b"IHDR":
        raise SystemExit("HOLD: missing native PNG header")
    if struct.unpack(">II", data[16:24]) != expected:
        raise SystemExit("HOLD: PNG dimensions differ from receipt")
print(f"Named Core Text families: {verified[0]}; wrap {w}x{h} -> {nw}x{nh}; PNG header/receipt consistency PASS")
