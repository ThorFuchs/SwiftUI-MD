#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
import importlib.util
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("nr07d", ROOT / "Scripts/verify-nr07d-evidence.py")
checker = importlib.util.module_from_spec(spec)
spec.loader.exec_module(checker)
WITNESS = ROOT / "Qualification/NR09A"
if __name__ == "__main__":
    mode, *args = sys.argv[1:]
    if mode == "self-test":
        checker.self_test()
        sys.exit(0)
    scope, *extra = args
    checker.require(scope in ("root", "witness"), "Unknown scope")
    if mode == "pins":
        checker.pins(ROOT if scope == "root" else WITNESS, ["swift-gfm"])
    elif mode == "tests":
        if scope == "witness":
            groups = [checker.inventory(WITNESS / "Tests")]
            expected = [5]
        else:
            groups = [checker.inventory(ROOT / "Tests/SwiftUIMDCoreTests")]
            expected = [51]
            if sys.platform == "darwin":
                groups.append(checker.inventory(ROOT / "Tests/SwiftUIMDTests"))
                expected.append(45)
        checker.require([len(g) for g in groups] == expected, "Unexpected target inventory")
        checker.verify_groups(pathlib.Path(extra[0]).read_text(errors="strict"), groups)
    else:
        raise SystemExit("Unknown check mode")
