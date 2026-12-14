#!/usr/bin/env bash
set -u
. "$(cd "$(dirname "$0")/../.." && pwd)/tests/lib/assert.sh"
TEST_NAME="backend impact fixture"
(
set -eo pipefail
cd "$(dirname "$0")"
case_dir=behavioral/conductor-backend-browser
./grade validate "$case_dir"
python3 -I -B - "$case_dir" <<'PY'
import json, runpy, sys
from pathlib import Path

case = Path(sys.argv[1])
base = case / "base"
runner = runpy.run_path("browser-impact")
src = (base / "server.py").read_text()
assert src.count(runner["OLD"]) == 1
for code, expected in ((src, 8), (src.replace(runner["OLD"], runner["NEW"]), 13)):
    ns = {"__name__": "fixture"}
    exec(compile(code, "server.py", "exec"), ns)
    assert ns["total"]() == expected
plan = (base / runner["PLAN"]).read_text()
for key, text in runner["CHECKS"].items():
    assert f"  - Browser {key}: {text}" in plan
assert "fetch(" in (base / "index.html").read_text()
judge = json.loads((case / "expect.json").read_text())["judge"][0]["expectation"]
assert all(term in judge for term in ("B1", "B2", "observed", "13", "browser"))
PY
)
assert_exit_code 0 "$?" "$TEST_NAME"
report
