#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Exact new producer admission, retaining historical verifier constants."""
import importlib.util
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("nr08d", ROOT / "Scripts/verify-nr08d-evidence.py")
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)
checker = module.checker
checker.PINS["swift-gfm"] = (None, "0cbe61ebe8cc513dc314ea121020a7133eb913c1")
scope, *extra = sys.argv[1:]
checker.require(len(extra) <= 1, "Expected at most one checkout directory")
checkout_dir = pathlib.Path(extra[0]) if extra else None
if scope == "witness":
    checker.pins(ROOT / "Qualification/NR09A", ["swift-gfm"], checkout_dir)
else:
    checker.require(scope in module.PACKAGES, "Unknown package scope")
    checker.pins(module.PACKAGES[scope], module.PINS[scope], checkout_dir)
