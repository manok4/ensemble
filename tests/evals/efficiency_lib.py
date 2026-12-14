"""Shared schema and evidence validation for the offline workflow trials."""
import json
import re

PAIR = "phase case scope host provider model effort route_mode cache fixture_sha256 repeat".split()
KEY = PAIR + ["arm"]
META = (set(KEY) - {"provider"}) | {"revision", "review_mode", "status"}
HOST = {"host_input", "compactions", "read_bytes"}
GRADES = {"false_positives", "unread_files"}
GATES = set("seeded_findings approvals trust ui independent_review coverage reuse side_effects clean".split())
PROVIDERS = ("claude", "codex", "antigravity", "agy")
HASH = r"[0-9a-f]{40}(?:[0-9a-f]{24})?"


def require(ok, message="invalid evidence"):
    if not ok:
        raise ValueError(message)


def unique(pairs):
    obj = dict(pairs)
    require(len(obj) == len(pairs), "duplicate JSON field")
    return obj


def decode(text):
    obj = json.loads(text, object_pairs_hook=unique)
    require(isinstance(obj, dict), "expected a JSON object")
    return obj


def read(path):
    try:
        return decode(path.read_text(encoding="utf-8"))
    except FileNotFoundError:
        return {}


def rows(path):
    try:
        with path.open(encoding="utf-8") as stream:
            return [decode(line) for line in stream]
    except FileNotFoundError:
        return None


def count(value):
    require(value is None or (type(value) is int and value >= 0), "invalid counter")
    return value


def metadata(data, cases):
    require(set(data) == META, "invalid metadata fields")
    case = cases.get(data["case"])
    require(case and data["phase"] in case["phases"], "unknown case or phase")
    require(data["arm"] in ("control", "candidate"))
    require(data["scope"] in ("stage", "route"))
    require(data["status"] in ("passed", "failed", "stopped", "unavailable"))
    require(data["host"] in PROVIDERS)
    require(re.fullmatch(r"[a-zA-Z0-9][a-zA-Z0-9_.-]{0,79}", data["model"]))
    require(data["effort"] in ("low", "medium", "high", "xhigh", "default"))
    require(data["route_mode"] in ("fix", "plan", "direct", "resume", "auto"))
    require(data["review_mode"] in ("full", "focused", "fallback", None))
    require(data["cache"] in ("cold", "warm", "unknown"))
    require(re.fullmatch(HASH, data["revision"]), "expected full revision")
    require(re.fullmatch(r"[0-9a-f]{64}", data["fixture_sha256"]))
    require(count(data["repeat"]), "repeat starts at one")
    return data, case
