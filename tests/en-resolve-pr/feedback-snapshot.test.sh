#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/../.."
. ./tests/lib/assert.sh
TEST_NAME="private PR feedback"
unset PYTHONOPTIMIZE
if python3 - <<'PY'
import copy, hashlib, json, os, re, subprocess, tempfile
from pathlib import Path

script = Path("skills/en-ship/scripts/ensemble-feedback-snapshot").absolute()
identity = ["--host","github.com","--repo","org/repo","--pr","42","--head","a"*40]
comment = dict(id="C", body="$(touch ran)", author={"login":"reviewer"})
thread = dict(id="T", isResolved=False, isOutdated=False, comments=dict(nodes=[comment]))
live = dict(review_threads=[dict(node=thread)], pr_comments=[dict(comment,id="P")],
            review_bodies=[dict(comment,id="R")], pr_author_replies=[dict(comment,id="A")],
            cross_invocation=dict(signal=True, resolved_threads=[dict(thread_id="H",first_comment_body="old")]))

def run(*args, data=live, ok=True):
    p = subprocess.run([script,*args], input=json.dumps(data), text=True, capture_output=True)
    assert p.returncode == (0 if ok else 1), (args,p.stderr)
    assert "touch ran" not in p.stdout+p.stderr and not Path("ran").exists()
    if not ok:
        assert not p.stdout
    return p.stdout.strip()

def save(*, args=identity, **kwargs):
    return run("save",*args,"--cycle","1","--ids","ids",**kwargs)

with tempfile.TemporaryDirectory() as tmp:
    os.chdir(tmp)
    subprocess.check_call(["git","init","-q"])
    Path("ids").write_text('["T"]')
    root = Path(".git/ensemble/feedback")
    save(data={},ok=False)
    save(data=dict(live,errors=[{}]),ok=False)
    token = save()
    assert re.fullmatch("[0-9a-f]{32}",token)
    folder = root/token
    file = folder/"snapshot.json"
    assert folder.stat().st_mode & 0o777 == 0o700 and file.stat().st_mode & 0o777 == 0o600
    record = json.loads(file.read_text())
    assert record["actionable"] == ["T"] and "touch ran" not in file.read_text()
    assert record["items"]["review_threads"]["T"] == hashlib.sha256(
        json.dumps({"node":thread},sort_keys=True,separators=(",",":")).encode()).hexdigest()
    assert len(record["items"]) == 5 and record["cycle"] == 1
    other = save(args=[x if x!="42" else "43" for x in identity])
    assert token != other
    record["created"] -= 301
    file.write_text(json.dumps(record))
    foreign = root/("f"*32)
    foreign.mkdir(mode=0o700)
    (foreign/"unknown").touch()
    (foreign/"snapshot.json").symlink_to(file.absolute())
    new = save()
    assert not folder.exists() and (foreign/"unknown").exists() and (foreign/"snapshot.json").is_symlink()
    run("drop",other)
    assert not (root/other).exists()
    root.chmod(0o755)
    save(ok=False)
    root.chmod(0o700)
    run("drop",new)
    assert not (root/new).exists()
    resolver = script.parents[2]/"en-resolve-pr"/"scripts"/script.name
    assert resolver.read_bytes() == script.read_bytes()
    script = resolver
    metrics = script.with_name("ensemble-run-metrics")
    ledger = subprocess.check_output(["bash",metrics,"start","--skill","en-resolve-pr"],text=True).strip()
    os.environ["ENSEMBLE_RUN_LEDGER"] = ledger
    token = save()
    def compare(*, data=live, args=identity, ok=True, token=token):
        out = run("compare",token,*args, data=data, ok=ok)
        if ok:
            return json.loads(out)
    assert compare()["pr_comments"] == dict(unchanged=["P"],new=[],removed=[],changed=[])
    changed = copy.deepcopy(live)
    changed["review_threads"][0]["node"]["comments"]["nodes"].append(dict(comment,id="Z"))
    changed["pr_comments"] = [dict(comment,id="N")]
    changed["review_bodies"][0]["body"] = "edited"
    changed["pr_author_replies"][0]["body"] = "answer"
    changed["cross_invocation"]["resolved_threads"][0]["first_comment_body"] = "edited"
    delta = compare(data=changed)
    # Visible is an independent allowlist, never inferred from actionability.
    def view(payload, visible):
        Path("visible").write_text(json.dumps(visible))
        p = subprocess.check_output([script,"present",token,*identity,"--visible","visible"],
                                    input=json.dumps(payload).encode())
        return json.loads(p)
    assert view(live,[]) == live
    assert view(changed,["T","P","R","H","A"]) == changed
    shown = view(live,["T"])
    assert shown["review_threads"] == [dict(id="T",status="unchanged")]
    assert shown["pr_comments"] == live["pr_comments"]
    assert not Path("ran").exists()
    assert delta["review_threads"]["changed"] == ["T"]
    assert delta["pr_comments"]["new"] == ["N"] and delta["pr_comments"]["removed"] == ["P"]
    for name in ("review_bodies","pr_author_replies","resolved_threads"):
        assert len(delta[name]["changed"]) == 1
    for index, value in ((1,"host"),(3,"another/repo"),(5,"12"),(7,"b"*40)):
        wrong = identity.copy()
        wrong[index] = value
        compare(args=wrong,ok=False)
    for wrong in ("../"+token, "e"*32, token.upper()):
        compare(token=wrong,ok=False)
    path = root/token/"snapshot.json"
    path.chmod(0o644)
    compare(ok=False)
    path.chmod(0o600)
    target = Path("private")
    path.rename(target)
    path.symlink_to(target.absolute())
    compare(ok=False)
    path.unlink()
    target.rename(path)
    entry = json.loads(path.read_text())
    for drift in (-301,60):
        path.write_text(json.dumps(dict(entry,created=entry["created"]+drift)))
        compare(ok=False)
        if drift < 0:
            run("present",token,*identity,"--visible","visible",ok=False)
    notes = [json.loads(line) for line in Path(ledger).read_text().splitlines()]
    assert [r["detail"] for r in notes if r.get("message")=="feedback-handoff"] == ["miss","miss","hit","expired"]
    assert token not in Path(ledger).read_text() and "touch ran" not in Path(ledger).read_text()
    path.write_text(json.dumps(entry))
    subprocess.check_call(["git","-c","user.name=Eval","-c","user.email=test@example.invalid",
                           "-c","commit.gpgSign=false","commit","--allow-empty","-qm","base"])
    subprocess.check_call(["git","worktree","add","-q","--detach","linked"])
    os.chdir("linked")
    compare(ok=False)
    Path("ids").write_text('["T"]')
    linked = save()
    assert compare(token=linked)["review_threads"]["unchanged"] == ["T"]
    run("drop",linked)
    os.chdir("..")
    run("drop",token)
PY
then
  pass "save, private modes, safe cleanup and invalid data"
else
  fail "snapshot contract"
fi
report
