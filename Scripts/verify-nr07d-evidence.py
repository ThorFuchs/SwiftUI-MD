#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Exact dependency and named Swift Testing evidence checks for NR07D."""
import collections
import json
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
ADAPTER = ROOT / "Adapters/SwiftUIMDRich"
PINS = {
    "swift-gfm": (None, "a0bb812c82225fe2e2d08c3bc2927e1b9f8f7d9b"),
    "swift-katex": ("0.2.1", "0a4b542ae56954bc0ab21c85fe3c3949428cf497"),
    "swift-mermaid": ("0.1.5", "7b5d315c8c3232808f190e85b31b1513508cbe9a"),
}

def require(condition, message):
    if not condition:
        raise SystemExit(message)

def git(path, *args):
    return subprocess.check_output(["git", "-C", str(path), *args], text=True).strip()

def pins(package, expected, checkout_dir=None):
    entries = json.loads((package / "Package.resolved").read_text())["pins"]
    actual = {entry["identity"]: entry for entry in entries}
    require(len(actual) == len(entries) and set(actual) == set(expected), "Unexpected pin closure")
    checkouts = checkout_dir or package / ".build/checkouts"
    for identity in sorted(expected):
        version, revision = PINS[identity]
        state = actual[identity]["state"]
        require(state.get("version") == version and state["revision"] == revision,
                "Wrong locked dependency: " + identity)
        found = [p for p in checkouts.iterdir() if p.is_dir() and p.name.lower() == identity]
        require(len(found) == 1, "Missing or duplicate checkout: " + identity)
        require(git(found[0], "rev-parse", "HEAD") == revision, "Wrong checkout HEAD: " + identity)
        require(not git(found[0], "status", "--porcelain", "--untracked-files=no"),
                "Modified dependency: " + identity)
        print(identity, version, revision, "clean")

def inventory(directory):
    names = []
    for path in sorted(directory.rglob("*.swift")):
        names += re.findall(r"@Test(?:\s+@\w+)*\s+func\s+(\w+)\s*\(", path.read_text())
    require(len(names) == len(set(names)), "Duplicate source test identity")
    return set(names)

START = r"(?:◇|\U001007c8)"
PASS = r"(?:✔|\U0010105b)"

def verify_groups(log, expected_groups):
    groups = re.split(r"(?m)^" + START + r"\s+Test run started\.\s*$", log)
    require(len(groups) == len(expected_groups) + 1, "Unexpected test process count")
    unmatched = [set(g) for g in expected_groups]
    for group in groups[1:]:
        starts = re.findall(r"(?m)^" + START + r"\s+Test (\w+)\(\) started\.$", group)
        passes = re.findall(r"(?m)^" + PASS + r"\s+Test (\w+)\(\) passed after ", group)
        summaries = re.findall(r"(?m)^" + PASS + r"\s+Test run with (\d+) tests?(?: in \d+ suites)? passed", group)
        require(len(summaries) == 1, "Missing/duplicate successful process summary")
        require(int(summaries[0]) == len(starts) == len(passes), "Process count mismatch")
        require(len(set(starts)) == len(starts) and collections.Counter(starts) == collections.Counter(passes),
                "Missing/duplicate start or pass")
        require(set(starts) in unmatched, "Unexpected process method identities")
        unmatched.remove(set(starts))
        print(f"{len(starts)} exact methods started and passed")
    require(not unmatched, "Missing target inventory")
    require(not re.search(r"(?im)^\S+\s+Test .* (?:failed|skipped|recorded an issue)", log),
            "Failed/skipped test or recorded issue")

def tests(scope, logfile, legacy=False):
    if scope == "root":
        groups = [inventory(ROOT / "Tests/SwiftUIMDCoreTests"), inventory(ROOT / "Tests/SwiftUIMDTests")]
        require([len(g) for g in groups] == [46, 38], "Unexpected root source inventory")
    else:
        names = inventory(ADAPTER / "Tests")
        require(len(names) == 6, "Unexpected adapter source inventory")
        if legacy:
            names.remove("actualLegacyProviderRunsProductionSessionAcrossAppearanceAndRefusal")
        groups = [names]
    verify_groups(logfile.read_text(errors="strict"), groups)

def ios_floors(scope, logfile):
    log = logfile.read_text(errors="strict")
    require("** BUILD SUCCEEDED **" in log, "Missing successful iOS build receipt")
    targets = collections.defaultdict(set)
    for line in log.splitlines():
        if "builtin-Swift-Compilation -- " not in line:
            continue
        module = re.search(r"(?:^|\s)-module-name\s+(\w+)(?:\s|$)", line)
        target = re.search(r"(?:^|\s)-target\s+(arm64|x86_64)-apple-ios(\d+(?:\.\d+)?)-simulator(?:\s|$)", line)
        if module and target:
            version = tuple(map(int, target[2].split(".")))
            targets[module[1]].add((target[1], version))
    floors = {"SwiftUIMDCore": (18, 0), "SwiftUIMD": (18, 0)}
    if scope == "adapter":
        floors.update({"SwiftUIMDRich": (18, 0), "KaTeX": (17, 0), "Mermaid": (17, 0)})
    for module, version in floors.items():
        require(targets[module] == {(a, version) for a in ("arm64", "x86_64")},
                f"Unexpected actual compiler targets for {module}: {targets[module]}")
        print(module, sorted(targets[module]))
    gfm = targets["SwiftGFM"]
    require({a for a, v in gfm} == {"arm64", "x86_64"} and
            all(v <= (18, 0) for a, v in gfm), f"Incompatible/missing SwiftGFM targets: {gfm}")
    print("SwiftGFM", sorted(gfm))

def self_test():
    def witness(start, ok, name):
        return f"{start}  Test run started.\n{start}  Test {name}() started.\n{ok}  Test {name}() passed after 0.1 seconds.\n{ok}  Test run with 1 test in 0 suites passed after 0.1 seconds.\n"
    good = witness("\U001007c8", "\U0010105b", "alpha") + witness("◇", "✔", "beta")
    verify_groups(good, [{"alpha"}, {"beta"}])
    for bad in (good.replace("beta() passed", "gamma() passed"), good.replace("1 test in", "2 tests in", 1),
                good + witness("◇", "✔", "beta"), good.replace("alpha() passed", "alpha() failed"),
                good.replace("alpha() started.", "alpha() started.\n◇ Test alpha() started.")):
        try:
            verify_groups(bad, [{"alpha"}, {"beta"}])
        except SystemExit:
            continue
        raise SystemExit("Negative control incorrectly accepted")
    print("Checker self-test PASS (two marker alphabets, five negative controls)")

if __name__ == "__main__":
    mode, *args = sys.argv[1:]
    if mode == "self-test":
        self_test()
        sys.exit(0)
    scope, *extra = args
    require(scope in ("root", "adapter"), "Unknown scope")
    package = ROOT if scope == "root" else ADAPTER
    if mode == "pins":
        pins(package, ["swift-gfm"] if scope == "root" else list(PINS),
             pathlib.Path(extra[0]) if extra else None)
    elif mode == "tests":
        tests(scope, pathlib.Path(extra[0]), legacy="--nr07b2" in extra[1:])
    elif mode == "ios-floors":
        ios_floors(scope, pathlib.Path(extra[0]))
    else:
        raise SystemExit("Unknown check mode")
