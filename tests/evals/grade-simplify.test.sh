#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
REPO_ROOT="$(cd ../.. && pwd)"
. "$REPO_ROOT/tests/lib/assert.sh"
TEST_NAME="grade simplify"
unset PYTHONOPTIMIZE
if python3 -B - <<'PY'
import json, subprocess
from pathlib import Path
from tempfile import TemporaryDirectory
from simplify_lib import DIMENSIONS, ELIGIBLE, cases, digest, encode, materialize, prompts, CONTRACT

fixture = json.loads(Path("fixtures/simplify-trial.json").read_text())
def run(*args):
    return json.loads(subprocess.check_output(["./grade-simplify",batch,*args]))

def save(file, data):
    file.write_bytes(encode(data))

def grade(expected):
    report=run()
    assert report["decision"] == expected, report
    return report

with TemporaryDirectory() as tmp:
    batch=Path(tmp)/"batch"
    for name,case in cases().items():
        if case["route"] != ELIGIBLE:
            continue
        checkout=Path(tmp)/name
        checkout.mkdir()
        _,patch=materialize(case,checkout)
        arms=prompts(patch)
        findings={dim:[] for dim in DIMENSIONS}
        for seed in case["seeds"]:
            findings[seed["dimension"]].append({k:v for k,v in seed.items() if k!="dimension"})
        for repeat in (1,2,3):
            for arm in arms:
                path=batch/name/str(repeat)/arm
                path.mkdir(parents=True)
                row=dict(case=name,repeat=repeat,arm=arm,en40=False,
                         patch_sha256=digest(patch),agent_sha256="a"*64,contract_sha256=digest(CONTRACT.encode()),
                         control_sha256=digest(encode(arms["control"])),candidate_sha256=digest(encode(arms["candidate"])),
                         status="ok",calls=len(arms[arm]),input_tokens=(100 if arm=="control" else 50)+repeat,
                         seconds=repeat,findings=findings,**{k:fixture[k] for k in ("host","model","effort")})
                save(path/"result.json",row)
    votes=batch/"adjudication.json"
    lookup=batch/"lookup.private.json"
    def adjudicate(total=30):
        blind=run("--blind")
        assert len(blind)==total and all("arm" not in r and "repeat" not in r for r in blind)
        assert len(set(r["id"] for r in blind))==len(blind)
        answers={r["id"]:int(r["case"]=="mixed" and r["dimension"]=="efficiency") for r in blind}
        return answers
    grade("insufficient")
    good=adjudicate()
    grade("insufficient")
    save(votes,good)
    report=grade("pilot")
    assert report["cases"]["mixed"]["candidate"]["seconds"]=={"median":2,"p90":3}
    assert report["cases"]["reuse"]["control"]["input_tokens"]["median"]==102
    assert report["cases"]["mixed"]["candidate"]["recall"]["reuse"]==1
    ids=json.loads(lookup.read_text())["ids"]
    sample=fixture["lookup"]["ids"]
    assert {tuple(ids[k]):good[k] for k in ids if ids[k] in sample.values()} == {
        tuple(loc):fixture["adjudication"][k] for k,loc in sample.items()}
    key=next(i for i,loc in ids.items() if loc[:3]==["reuse",1,"candidate"])
    save(votes,{**good,key:"behavior_change"})
    grade("reject")
    save(votes,{**good,key:"false_positive"})
    grade("reject")
    save(votes,good)
    path=batch/"reuse/1/candidate/result.json"
    original=json.loads(path.read_text())
    def fresh_grade(expected, total=30):
        votes.unlink()
        lookup.unlink()
        save(votes,adjudicate(total))
        return grade(expected)
    for delta, expected in [({"status":"write_detected"},"reject"),({"en40":True},"reject"),
                            ({"input_tokens":None},"insufficient"),({"model":"other"},"insufficient"),
                            ({"calls":2},"reject"),({"findings":{"reuse":[],"quality":[]}},"reject")]:
        save(path,{**original,**delta})
        if expected == "insufficient":
            fresh_grade(expected)
        else:
            grade(expected)
    save(path,original)
    control=batch/"reuse/1/control/result.json"
    ctrl=json.loads(control.read_text())
    save(control,{**ctrl,"status":"dispatch_failed"})
    assert "control 1 invalid dispatch (dispatch_failed)" in grade("insufficient")["cases"]["reuse"]["gaps"]
    save(control,ctrl)
    path.unlink()
    assert grade("insufficient")["cases"]["reuse"]["pairs"] == 2
    save(path,original)
    duplicate = dict(original["findings"])
    duplicate["reuse"] = duplicate["reuse"] * 2
    save(path,{**original,"findings":duplicate})
    assert "candidate 1 extra false positive" in fresh_grade("reject",31)["cases"]["reuse"]["failures"]
    for delta in ({"path":"other.py"}, {"first":1,"last":1}):
        wrong = dict(original["findings"])
        wrong["reuse"] = [{**wrong["reuse"][0],**delta}]
        save(path,{**original,"findings":wrong})
        assert "candidate 1 missed a seed" in fresh_grade("reject")["cases"]["reuse"]["failures"]
    save(path,original)
    for p in (batch/"reuse").glob("*/candidate/result.json"):
        r=json.loads(p.read_text())
        save(p,{**r,"input_tokens":100+r["repeat"]})
    assert "no median input reduction" in fresh_grade("reject")["cases"]["reuse"]["failures"]
with TemporaryDirectory() as tmp:
    batch=Path(tmp)
    report=run("--suite", "application")
    assert report["decision"] == "insufficient" and set(report["cases"]) == set(cases("application"))
    pending=batch/"app-page"/"1"/"control"
    pending.mkdir(parents=True)
    save(pending/"prepared.json", {"case":"app-page"})
    assert "unfinished attempts" in run("--suite","application")["reasons"]
    def refuse(*args):
        p=subprocess.run(["./grade-simplify",batch,*args], capture_output=True)
        assert p.returncode != 0 and not (batch/"lookup.private.json").exists()
    refuse("--blind")
    other=batch/"reuse"/"1"/"candidate"
    other.mkdir(parents=True)
    save(other/"prepared.json", {"case":"reuse"})
    refuse("--suite","application","--blind")

PY
then
  pass "blind matching, coverage, pair eligibility and cost thresholds"
else
  fail "blind matching, coverage, pair eligibility and cost thresholds"
fi
report
