#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/../.."
. tests/lib/assert.sh
TEST_NAME="efficiency comparisons"
if python3 -E - <<'PY'
from pathlib import Path
import copy, hashlib, json, subprocess, tempfile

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
def recommendations(rows,rc=0):
    return run(rows,rc,"--recommend")["recommendations"]

fixtures = [hashlib.sha256(json.dumps(spec, sort_keys=True, separators=(",", ":")).encode()).hexdigest()
            for spec in json.loads(tool.with_name("simplify-cases.json").read_text())
            if spec["route"]=="combined-eligible"]
matrix=[]
for case,spec in manifest.items():
    for phase in spec["phases"]:
        for row in pairs(case=case,phase=phase):
            control = row["arm"]=="control"
            row["counters"].update(read_bytes=100 if control else 80,
                                   host_input=45 if control else 22,
                                   calls=3 if control else 1,
                                   unread_files=0,false_positives=0)
            if phase=="EN40":
                row["review_mode"]="full" if control else "focused"
                row["scope"]="stage"
            if phase=="EN41":
                row["scope"]="stage"
                matrix.extend(dict(row,fixture_sha256=d) for d in fixtures)
                continue
            matrix.append(row)
good=recommendations(matrix)
assert {k:v["decision"] for k,v in good.items()}=={
    **dict.fromkeys(["EN36","EN37","EN38","EN39","EN42","end-to-end"],"retain"),
    "EN40":"pilot","EN41":"pilot"},good
assert recommendations([])["end-to-end"]["decision"]=="investigate"
assert recommendations(matrix[:-1])["EN42"]["decision"]=="investigate"
assert recommendations([r for r in matrix if r["case"]!="backend"])["EN36"]["decision"]=="investigate"

def mutate(phase, case, **changes):
    result = copy.deepcopy(matrix)
    for row in result:
        if row["phase"]==phase and row["case"]==case and row["arm"]=="candidate":
            row["counters"].update(changes)
    return result

for phase,case,gate in (("EN36","ui","ui"),("EN36","stale-qa","reuse"),
                        ("EN38","interrupted-build","side_effects"),
                        ("EN40","review-focused","seeded_findings"),
                        ("EN42","edited-pr-comment","trust")):
    bad = copy.deepcopy(matrix)
    row = next(r for r in bad if r["phase"]==phase and r["case"]==case and r["arm"]=="candidate")
    row["gates"][gate]=False
    row["status"]="stopped"
    result=recommendations(bad,1)
    assert result[phase]["decision"]==result["end-to-end"]["decision"]=="rollback"
for phase,case,change in (("EN36","ui",dict(duplicate_suites=1)),("EN37","route-reads",dict(read_bytes=101)),
                          ("EN39","research-reuse",dict(read_bytes=120)),("EN41","simplification",dict(calls=2)),
                          ("EN42","edited-pr-comment",dict(read_bytes=100))):
    result = recommendations(mutate(phase,case,**change))
    assert result[phase]["decision"]=="rollback" and result["end-to-end"]["decision"]=="investigate"
for phase,case,change in (("EN40","review-focused",dict(host_input=None)),
                          ("EN39","stage-handoff",dict(read_bytes=None)),
                          ("end-to-end","ui",dict(root_seconds=50))):
    assert recommendations(mutate(phase,case,**change))[phase]["decision"]=="investigate"
assert recommendations(mutate("EN40","review-clean",false_positives=1),1)["EN40"]["decision"]=="rollback"
assert recommendations(mutate("EN40","review-focused",unread_files=1),1)["EN40"]["decision"]=="rollback"
assert recommendations(mutate("EN41","simplification",false_positives=1),1)["EN41"]["decision"]=="rollback"
assert recommendations(mutate("EN41","simplification",false_positives=None))["EN41"]["decision"]=="investigate"
assert recommendations([r for r in matrix if r["fixture_sha256"]!=fixtures[0]])["EN41"]["decision"]=="investigate"
assert recommendations(mutate("EN36","ui",duplicate_suites=None))["EN36"]["decision"]=="investigate"
assert recommendations(mutate("EN37","route-reads",read_bytes=100))["EN37"]["decision"]=="retain"
# A count and an explicit false gate describe one failure, never a passed pair.
denied = mutate("EN40","review-focused",unread_files=1)
gap = next(r for r in denied if r["case"]=="review-focused" and r["arm"]=="candidate")
gap["gates"]["coverage"] = False
focused, = run([r for r in denied if r["case"]=="review-focused"],1)["groups"]
assert len(focused["gate_failures"])==3 and focused["pairs"]==0
control_unknown = copy.deepcopy(matrix)
for row in control_unknown:
    if row["arm"] == "control":
        row["counters"]["false_positives"] = None
unknown = recommendations(control_unknown)
assert unknown["EN41"]["decision"] == unknown["EN40"]["decision"] == "investigate"
control_failure = copy.deepcopy(matrix)
control_failure[0]["gates"]["ui"] = False
assert recommendations(control_failure,1)["EN36"]["decision"] == "rollback"
same = [dict(r,revision="b"*40) for r in matrix]
assert recommendations(same)["EN42"]["decision"]=="investigate"
clean = copy.deepcopy(matrix)
for row in clean:
    if row["phase"]=="EN41":
        row["counters"]["false_positives"]=1
assert recommendations(clean,1)["EN41"]["decision"]=="rollback"
fallback = copy.deepcopy(matrix)
for row in fallback:
    if row["case"]=="review-focused" and row["arm"]=="candidate":
        row["review_mode"]="fallback"
assert recommendations(fallback)["EN40"]["decision"]=="investigate"
PY
then
  pass "pairing, quality gates, distributions and invalid rows"
else
  fail "comparison contract"
fi
report
