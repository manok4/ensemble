#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
REPO_ROOT="$(cd ../.. && pwd)"
. "$REPO_ROOT/tests/lib/assert.sh"
TEST_NAME="simplify trial"
unset PYTHONOPTIMIZE
if python3 -B - <<'PY'
import json, os, subprocess, tempfile
from pathlib import Path
from simplify_lib import DIMENSIONS, SKILL

fixture = json.loads(Path('fixtures/simplify-trial.json').read_text())
Path("results").mkdir(exist_ok=True)
def run(*args, success=True):
    p = subprocess.run(["./simplify-trial", *args], capture_output=True, text=True)
    assert (p.returncode == 0) == success, (args, p.stdout, p.stderr)
    return Path(p.stdout.strip())

def prepare(case, arm, repeat):
    return run("prepare", case, arm, str(repeat))

def record(folder, responses, status, tokens="12"):
    report = dict(host=fixture["host"], model=fixture["model"], effort=fixture["effort"],
                  calls=len(responses), responses=responses)
    raw = folder / "host.json"
    raw.write_text(json.dumps(report))
    args = ("record",folder,raw,"--seconds","1.25","--input-tokens",tokens)
    run(*args, success=status=="ok")
    result = json.loads((folder / "result.json").read_text())
    assert result["status"] == status and result["calls"] == len(responses)
    run(*args,success=False)
    assert result == json.loads((folder / "result.json").read_text())
    return result

with tempfile.TemporaryDirectory(dir='results') as batch:
    os.environ["ENSEMBLE_SIMPLIFY_BATCH"] = Path(batch).name
    os.environ["ENSEMBLE_EVAL_FOCUSED_TESTING"] = "0"
    os.environ.pop("ENSEMBLE_SIMPLIFY_AGENT", None)
    os.environ["GIT_OPTIONAL_LOCKS"] = "0"

    with tempfile.TemporaryDirectory(dir='results') as app:
        os.environ["ENSEMBLE_SIMPLIFY_BATCH"] = Path(app).name
        run("prepare","app-cart","control","1",success=False)
        run("prepare","clean","control","1","--suite","application",success=False)
        run("prepare","clean","control","1","--suite","other",success=False)
        for arm, calls in (("control",3), ("candidate",1)):
            folder=run("prepare","app-cart",arm,"1","--suite","application")
            assert len(list(folder.glob("*.prompt"))) == calls
            record(folder, [json.dumps({d:[]}) for d in DIMENSIONS] if calls == 3 else
                   [json.dumps({d:[] for d in DIMENSIONS})], "ok")
        run("prepare","reuse","control","2",success=False)
    os.environ["ENSEMBLE_SIMPLIFY_BATCH"] = Path(batch).name
    for case in ("gated","security","docs"):
        folder = prepare(case, "candidate", 1)
        assert not list(folder.glob("*.prompt")) and (folder/"route.json").is_file()
    for case in ("reuse","clean"):
        pair=[]
        for arm in ("control","candidate"):
            folder = prepare(case,arm,1)
            run("prepare",case,arm,"1",success=False)
            prompts=list(folder.glob("*.prompt"))
            assert len(prompts)==(3 if arm=="control" else 1)
            for rule in SKILL.read_text().splitlines():
                if "- **Dimension " in rule:
                    assert sum(rule.strip() in p.read_text() for p in prompts)==1
            assert not subprocess.check_output(["git","status","--porcelain"], cwd=folder/"checkout")
            responses=fixture[("clean_" if case=="clean" else "")+arm]
            row=record(folder,responses,"ok","null")
            assert row["input_tokens"] is None and set(row["findings"])==set(DIMENSIONS)
            pair.append(row)
        for key in ("patch_sha256","agent_sha256","control_sha256","candidate_sha256"):
            assert pair[0][key]==pair[1][key] and len(pair[0][key])==64
    for n, raw in enumerate(['{}','{"reuse":[],"reuse":[],"efficiency":[],"quality":[]}', 'not JSON'],2):
        record(prepare("clean","candidate",n),[raw],"missing_dimension")
    record(prepare("clean","control",2),fixture["clean_control"][:2],"dispatch_failed")
    folder=prepare("clean","candidate",5)
    (folder/"checkout"/"extra").write_text("new")
    record(folder,fixture["clean_candidate"],"write_detected")
    folder=prepare("clean","candidate",6)
    os.environ["ENSEMBLE_EVAL_FOCUSED_TESTING"]="1"
    record(folder,fixture["clean_candidate"],"guard_violation")
    run("prepare","clean","candidate","7",success=False)
PY
then
  pass "matched prompts, controls, guard, failure retention and exclusivity"
else
  fail "matched prompts, controls, guard, failure retention and exclusivity"
fi
report
