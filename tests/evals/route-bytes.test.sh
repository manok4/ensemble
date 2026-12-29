#!/usr/bin/env bash
set -u
cd "$(dirname "$0")/../.." || exit 1
. tests/lib/assert.sh
TEST_NAME="route byte accounting"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
tool=tests/evals/route-bytes
mkdir -p "$T/tests/evals" "$T/skills/en-case/references"
cp "$tool" "$T/tests/evals/" || exit 1
python3 -E - "$T" <<'PY'
import json, subprocess, sys
from pathlib import Path

root = Path(sys.argv[1])
folder = root / "skills/en-case"
entry = folder / "SKILL.md"
ref = folder / "references/detail.md"
manifest = root / "tests/evals/route-reads.json"

def read(path):
    return {"skill":"en-case", "path":str(path.relative_to(root))}

def run(paths, edges=(), valid=True):
    manifest.write_text(json.dumps({"cases":{"case":list(map(read,paths))}, "conditional_edges":edges}))
    p = subprocess.run([manifest.parent / "route-bytes", "--json"], text=True, capture_output=True)
    if valid:
        assert p.returncode == 0, p.stderr
        return json.loads(p.stdout)["cases"]["case"]
    assert p.returncode != 0 and not p.stdout, p

entry.write_bytes(b"x"*140)
assert run([entry])["total_bytes"] == 140
entry.write_text("`references/detail.md`".ljust(100))
ref.write_bytes(b"x"*40)
assert run([entry,ref])["total_bytes"] == 140
assert run([entry,ref,ref])["by_skill"] == {"en-case":180}
run([entry], valid=False)
run([ref], valid=False)
run([], valid=False)
edge = dict(source=read(entry)["path"], target=read(ref)["path"], cases=[])
run([entry], [edge])
run([entry,ref], [edge], False)
entry.write_text("[details](references/detail.md)")
run([entry], valid=False)
entry.write_text("`references/$mode.md`")
run([entry,ref], valid=False)
run([entry], [edge], False)
run([entry,ref], [dict(edge, cases=["case"])])
entry.write_text("`references/detail.md`")
other = folder / "references/other.md"
ref.write_text("`references/other.md`")
run([entry,ref], valid=False)
other.write_text("`references/detail.md`")
run([entry,ref,other])
ref.unlink()
run([entry], valid=False)
ref.symlink_to(manifest)
run([entry,ref], valid=False)
PY
assert_exit_code 0 "$?" "count repeated reads, follow references and reject unsafe or incomplete routes"
"$tool" --json > "$T/report"
assert_exit_code 0 "$?" "validate the repository manifest"
jq -e '.cases["fresh-plan"] | .by_skill["en-conductor"] > 0 and .by_skill["en-plan"] > 0 and
  (.by_skill | add) == .total_bytes and (.reads | map(.bytes) | add) == .total_bytes' "$T/report" >/dev/null
assert_exit_code 0 "$?" "nested skills contribute to the total"
# A pointer graph cannot detect deletion of an entire nested stage.
jq -e '.cases | map_values([.reads[] | select(.path | endswith("/SKILL.md")) | .skill[3:]] | join(" ")) == {
  "fresh-plan":"conductor plan build simplify review qa",
  "fresh-plan-ui":"conductor plan build simplify review qa",
  "fix-success":"conductor fix debug review qa ship",
  "clean-reroute":"conductor fix plan build simplify review qa",
  "edited-reroute":"conductor fix debug",
  "resume":"conductor ship",
  "resumed-fix":"conductor fix debug review qa",
  "full-cross":"review", "report-only":"review", "quick-review":"review",
  "explicit-host":"review", "raised-full":"review", "peer-fallback":"review"
}' "$T/report" >/dev/null
assert_exit_code 0 "$?" "retain all thirteen control routes and their nested stages"
jq -e 'all(.cases[].reads[]; .path != "skills/en-fix/references/run-metrics.md")' "$T/report" >/dev/null
assert_exit_code 0 "$?" "routine fixes never need the Fix metrics schema"
jq -e '[.cases | to_entries[] | select(any(.value.reads[]; .path == "skills/en-fix/references/risk-override.md")) | .key] == ["edited-reroute"]' "$T/report" >/dev/null
assert_exit_code 0 "$?" "only the route that discovers risk after editing reads the override policy"
report
