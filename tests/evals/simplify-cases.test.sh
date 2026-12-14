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
applications = cases("application")
assert set(applications) == {"app-duration", "app-cart", "app-orders", "app-page"}
assert applications.keys().isdisjoint(items)
assert not applications["app-page"]["seeds"]
assert {s["dimension"] for c in applications.values() for s in c["seeds"]} == set(DIMENSIONS)
for case in applications.values():
    with TemporaryDirectory() as folder:
        route, patch = materialize(case, Path(folder), suite="application")
        assert route == "combined-eligible"
        for source in case["before"].values():
            assert all((" " + line) in patch.decode().splitlines() for line in source.splitlines() if line)
bad = deepcopy(applications["app-orders"])
bad["seeds"][0].update(first=999, last=999)
refused(lambda: check(bad), "seed outside changed lines")

# Run only these checked-in Python examples, never model responses or trial files.
def example(case, name):
    source = applications["app-" + case]["after"][case + ".py"]
    namespace = {}
    exec(compile(source, case + ".py", "exec"), namespace)
    return namespace[name]

total = example("duration", "total_seconds")
assert total([" 1h ", "30m", "5s"]) == 5405 and total([]) == 0
refused(lambda: total(["2m", "3d"]), "bad duration")
cart = example("cart", "cart_lines")
assert cart([("A", 2, True), ("B", 0, True), ("C", 1, False)], {"A", "B", "C"}) == [("A", 2)]
assert cart([("A", 2, True)], set()) == []
refused(lambda: cart([("A",)], {"A"}))
orders = example("orders", "branch_counts")
assert orders([(1, " East "), (2, "WEST"), (3, "east")], (2,)) == {"east": 2}
assert orders([], ()) == {}
refused(lambda: orders([(1,)], ()))
page = example("page", "page_orders")
assert page([1, 2, 3, 4, 5], 2, 2) == [3, 4]
assert page([1, 2, 3], 2, 2) == [3] and page([], 1, 2) == []
refused(lambda: page([], 0, 2))
refused(lambda: page([], 1, 0))

PY
then
  pass "tiers, routes, changed lines and invalid controls"
else
  fail "tiers, routes, changed lines and invalid controls"
fi
report
