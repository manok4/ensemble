#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
REPO_ROOT="$(cd ../.. && pwd)"
. "$REPO_ROOT/tests/lib/assert.sh"
TEST_NAME="simplify cases"
unset PYTHONOPTIMIZE
if python3 -B - <<'PY'
from copy import deepcopy
from pathlib import Path
from tempfile import TemporaryDirectory
from simplify_lib import cases, materialize, validate_cases, DIMENSIONS, SKILL

def check(case):
    with TemporaryDirectory() as folder:
        return materialize(case, Path(folder))[0]

def refused(action, reason=None):
    try:
        action()
    except ValueError as exc:
        assert reason is None or reason in str(exc), exc
        return
    raise AssertionError("accepted an invalid fixture")

items = cases()
assert set(items) >= {"reuse", "quality", "efficiency", "mixed", "clean", "docs", "security", "gated"}
assert set(DIMENSIONS) == {s["dimension"] for c in items.values() for s in c["seeds"]}
assert "no substantive human-authored code" in SKILL.read_text()
for name, case in items.items():
    route = check(case)
    if name == "docs":
        assert route == "skip"
    elif name in ("security", "gated"):
        assert route == "ordinary"
    else:
        assert route == case["route"]
assert len(items["mixed"]["seeds"]) == 2 and not items["clean"]["seeds"]
sample = items["reuse"]
with TemporaryDirectory() as folder:
    mixed = dict(sample, after={**sample["after"], "README.md":"# Catalog"})
    route, patch = materialize(mixed, Path(folder))
    assert route == "combined-eligible" and b"catalog.py" in patch and b"README.md" not in patch
refused(lambda: validate_cases([sample, sample]))
validate_cases([dict(sample, after={**sample["after"], "safe.py":"x"})])
for path in ("../escape", "/tmp/file", ".git/config", "x/../y"):
    refused(lambda: validate_cases([dict(sample, after={**sample["after"], path:"x"})]), "unsafe file map")
refused(lambda: check(dict(sample, tier="full")))
bad = deepcopy(sample)
bad["seeds"][0].update(first=1, last=1)
refused(lambda: check(bad))
for key in ("gated", "destructive", "scope", "substantive"):
    case = dict(sample, route="ordinary")
    del case[key]
    assert check(case) == "ordinary"
assert check(dict(sample, scope="file", route="ordinary")) == "ordinary"
assert check(dict(sample, destructive=True, route="ordinary")) == "ordinary"
PY
then
  pass "tiers, routes, changed lines and invalid controls"
else
  fail "tiers, routes, changed lines and invalid controls"
fi
report
