#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/../.."
. tests/lib/assert.sh
TEST_NAME="efficiency comparisons"
if python3 -E - <<'PY'
from pathlib import Path
import copy, json, subprocess, tempfile

tool = Path("tests/evals/compare-efficiency")
manifest = json.loads(tool.with_name("efficiency-cases.json").read_text())

def trial(arm, repeat, case="ui", phase="EN36"):
    counters = dict(root_seconds=(10 if arm=="control" else 9)*repeat,
                    watch_seconds=None, host_input=None, peer_input=None, cache_read=0,
                    compactions=None, duplicate_suites=int(arm=="control"), calls=None,
                    read_bytes=None, unread_files=None, false_positives=None)
    return dict(schema=1, phase=phase, case=case, scope="route", host="codex",
                route_mode="plan", provider="claude", model="m", effort="high", cache="cold",
                fixture_sha256="c"*64, arm=arm, revision=("a" if arm=="control" else "b")*40,
                status="passed", review_mode=None, repeat=repeat, counters=counters,
                gates=dict.fromkeys(manifest[case]["gates"],True))

def pairs(**kw):
    return [trial(arm,i,**kw) for i in (1,2,3) for arm in ("control","candidate")]

def run(rows, rc=0, *options):
    with tempfile.TemporaryDirectory() as d:
        path = Path(d)/"attempts.jsonl"
        path.write_text("".join(json.dumps(row)+"\n" for row in rows))
        p = subprocess.run([tool,path,"--json",*options],capture_output=True,text=True)
        assert p.returncode == rc, (p.returncode,p.stderr,p.stdout[:400])
        if rc==2:
            assert not p.stdout
            return
        return json.loads(p.stdout)

rows = pairs()
group, = run(rows)["groups"]
assert group["pairs"]==3 and group["status"]=="measured"
stats = group["counters"]
assert stats["root_seconds"]["delta"]==dict(n=3,median=-2,p90=-1)
assert stats["root_seconds"]["candidate"]["p90"]==27
assert stats["cache_read"]["candidate"]["median"]==0
assert stats["compactions"]["control"]==dict(n=0,median=None,p90=None)
assert run(rows[:4])["groups"][0]["status"]=="insufficient"
assert run(rows[:-1])["groups"][0]["unmatched"]==1
for key, value in (("cache","warm"),("effort","low"),("provider","codex"),("scope","stage")):
    changed = rows[:-1]+[dict(rows[-1],**{key:value})]
    assert [g["status"] for g in run(changed)["groups"]]==["insufficient"]*2
for state in ("failed","unavailable","stopped"):
    changed = rows[:-1]+[dict(rows[-1],status=state)]
    g, = run(changed)["groups"]
    assert g["pairs"]==2 and g["statuses"][state]==1 and g["status"]=="insufficient"
    blocked = dict(changed[-1],gates={"ui":False})
    assert run(rows[:-1]+[blocked],1)["groups"][0]["status"]=="failed"
assert run(rows[:-1]+[dict(rows[-1],gates={})])["groups"][0]["status"]=="insufficient"
run(rows+rows[:1],2)
for change in (dict(revision="d"*40),dict(schema=True),dict(arm="test"),dict(repeat=0),
               dict(counters={}),dict(gates={"extra":True}),dict(extra=1),dict(provider="other"),
               dict(counters=dict(rows[-1]["counters"],root_seconds=-1))):
    run(rows[:-1]+[dict(rows[-1],**change)],2)
PY
then
  pass "pairing, quality gates, distributions and invalid rows"
else
  fail "comparison contract"
fi
report
