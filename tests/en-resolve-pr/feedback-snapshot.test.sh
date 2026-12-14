#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/../.."
. ./tests/lib/assert.sh
TEST_NAME="private PR feedback"
unset PYTHONOPTIMIZE
if python3 - <<'PY'
import copy, hashlib, json, os, re, subprocess, tempfile, time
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
PY
then
  pass "save, private modes, safe cleanup and invalid data"
else
  fail "snapshot contract"
fi
report
