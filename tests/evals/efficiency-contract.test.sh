#!/usr/bin/env bash
# Offline EN43 imports. No host or peer sessions.
set -u
cd "$(dirname "$0")/../.." || exit 1
. tests/lib/assert.sh
TEST_NAME="efficiency trial contract"
git check-ignore -q tests/evals/results/trial/attempts.jsonl
assert_exit_code 0 "$?" "trial evidence stays out of Git"

python3 -E - <<'PY'
import json
from pathlib import Path
import subprocess
import tempfile

base = Path("tests/evals")
results = base / "results"
results.mkdir(exist_ok=True)
revision = subprocess.check_output(["git", "rev-parse", "HEAD"], text=True).strip()
metadata = dict(phase="EN36", case="ui", scope="route", arm="control",
                revision=revision, host="codex", model="gpt-5", effort="high",
                route_mode="plan", review_mode=None, cache="cold",
                fixture_sha256="a"*64, repeat=1, status="passed")
root = dict(schema=1, skill="en-conductor", run_id="root", duration_s=20,
            counts=dict(child=1), detail=dict(peer=[], watch_seconds=[]))
peer = dict(peer="claude", decision="on", tokens_in=14, cached_input_tokens=0)
child = dict(schema=1, skill="en-build", run_id="build", duration_s=17,
             parent_run_id="root", parent_skill="en-conductor",
             detail=dict(peer=[peer], watch_seconds=[2, 3]))
grades = dict(gates=dict(ui=True, reuse=True), false_positives=0, unread_files=None)
command = dict(suite="unit", tree=revision)

with tempfile.TemporaryDirectory(dir=results) as folder:
    trial = Path(folder) / "attempt"
    trial.mkdir()
    log = trial.parent / "attempts.jsonl"

    def put(name, value):
        rows = value if name.endswith("jsonl") else [value]
        (trial / name).write_text("".join(json.dumps(r)+"\n" for r in rows))

    def record(accept=True, **changes):
        put("metadata.json", dict(metadata, **changes))
        before = log.read_bytes() if log.exists() else b""
        proc = subprocess.run([base / "record-efficiency", trial], capture_output=True)
        if not accept:
            assert proc.returncode == 2 and log.read_bytes() == before, proc
            return
        assert proc.returncode == 0, proc
        after = log.read_bytes()
        assert after.startswith(before) and after.endswith(b"\n")
        return json.loads(after[len(before):])

    put("rollup.jsonl", [child, root])
    put("grades.json", grades)
    put("dispatch.jsonl", [{"kind":"dispatch"}]*2)
    put("commands.jsonl", [command, dict(command, suite="integration"), command])
    row = record()
    assert row["schema"] == 1 and row["provider"] == "claude" and row["status"] == "passed"
    assert row["counters"] == dict(root_seconds=20, watch_seconds=5, calls=2,
        peer_input=14, cache_read=0, host_input=None, compactions=None, read_bytes=None,
        duplicate_suites=1, false_positives=0, unread_files=None)
    record(False, revision="b"*40, review_mode="full")  # same pairing key and arm
    for change in [dict(revision=""), dict(status="ok"), dict(prompt="private"),
                   dict(model="raw comment"), dict(repeat=True), dict(case="unknown"),
                   dict(provider="codex"), dict(counters={}), dict(root_seconds=1)]:
        record(False, arm="candidate", **change)
    put("host.json", dict(host_input=1, read_bytes=0, compactions=0, calls=0))
    record(False, arm="candidate")
    put("host.json", dict(host_input=1, read_bytes=0, compactions=0))
    child["detail"]["peer"].append(dict(peer="codex", decision="off"))
    put("rollup.jsonl", [root, child])
    row = record(repeat=10)
    assert row["provider"] == "claude" and row["counters"]["peer_input"] == 14
    child["detail"]["peer"].pop()
    put("rollup.jsonl", [root, dict(child, counts=dict(peer=2, watch=3))])
    row = record(repeat=11)
    assert all(row["counters"][k] is None for k in ("peer_input", "cache_read", "watch_seconds"))
    peer["peer"] = "unknown"
    put("rollup.jsonl", [root, child])
    row = record(repeat=12)
    assert row["status"] == "unavailable" and row["counters"]["peer_input"] is None
    peer["peer"] = "claude"
    peer["tokens_in"] = None
    put("rollup.jsonl", [root, child])
    row = record(arm="candidate", status="stopped")
    assert row["status"] == "stopped" and row["counters"]["root_seconds"] == 20
    assert row["counters"]["peer_input"] is row["counters"]["cache_read"] is None
    assert row["counters"]["host_input"] == 1 and row["counters"]["read_bytes"] == 0
    put("rollup.jsonl", [root, child, child])
    record(False, repeat=2)
    put("rollup.jsonl", [root, dict(child, parent_run_id="absent")])
    record(False, repeat=2)
    put("rollup.jsonl", [root])
    assert record(repeat=2)["status"] == "unavailable"
    child["detail"]["peer"].append(dict(peer, peer="codex"))
    put("rollup.jsonl", [root, child])
    assert record(repeat=3)["status"] == "unavailable"
    row = record(repeat=8, status="stopped")
    assert row["provider"] == "mixed" and row["status"] == "unavailable"
    assert row["counters"]["root_seconds"] == 20
    (trial / "rollup.jsonl").unlink()
    (trial / "dispatch.jsonl").unlink()
    row = record(repeat=9)
    assert row["status"] == "unavailable"
    for key in ("calls", "root_seconds", "watch_seconds", "peer_input", "cache_read"):
        assert row["counters"][key] is None
    for repeat, events in enumerate([[], [dict(peer="claude", decision="off")]], 14):
        put("rollup.jsonl", [root, dict(child, detail=dict(peer=events, watch_seconds=[]))])
        row = record(repeat=repeat)
        assert row["provider"] == "none" and row["status"] == "passed"
        assert row["counters"]["peer_input"] == row["counters"]["cache_read"] == 0
    put("rollup.jsonl", [root, dict(child, detail=dict(watch_seconds=[]))])
    row = record(repeat=16)
    assert row["counters"]["peer_input"] is row["counters"]["cache_read"] is None
    put("rollup.jsonl", [dict(root, counts={})])
    (trial / "commands.jsonl").unlink()
    put("grades.json", dict(gates=dict(ui=True)))
    row = record(repeat=4)
    assert row["status"] == "unavailable" and row["counters"]["duplicate_suites"] is None
    put("grades.json", dict(gates=dict(ui=True, reuse=False)))
    row = record(repeat=5)
    assert row["gates"]["reuse"] is False and row["status"] == "failed"
    put("grades.json", dict(gates=dict(ui=True, reuse=True, comment=True)))
    record(False, repeat=6)
    put("grades.json", grades)
    put("commands.jsonl", [dict(command, comment="raw")])
    record(False, repeat=6)
    put("commands.jsonl", [])
    assert record(repeat=6)["counters"]["duplicate_suites"] == 0
    manifest = json.loads((base / "efficiency-cases.json").read_text())
    put("grades.json", dict(gates=dict(reuse=False)))
    assert record(phase="EN38", case="interrupted-build", repeat=13)["status"] == "failed"
    for name, case in manifest.items():
        if case.get("pending") or not Path(case["fixture"]).is_file():
            put("grades.json", dict(gates=dict.fromkeys(case["gates"], True)))
            assert record(phase=case["phases"][0], case=name, repeat=7)["status"] == "unavailable"
PY
assert_exit_code 0 "$?" "offline imports preserve evidence and reject malformed inputs"
report
