"""Shared fixture and evidence rules for the offline simplifier comparison."""
import hashlib
import json
from pathlib import Path
import re
import subprocess

HERE = Path(__file__).resolve().parent
SKILL = HERE.parents[1] / "skills/en-simplify/SKILL.md"
TIER = SKILL.parents[1] / "en-review/scripts/ensemble-review-tier"
DIMENSIONS = ("reuse", "quality", "efficiency")
ELIGIBLE = "combined-eligible"


def require(condition, message):
    if not condition:
        raise ValueError(message)


def unique(items):
    obj = {}
    for key, value in items:
        require(key not in obj, f"duplicate key {key}")
        obj[key] = value
    return obj


def parse(text):
    return json.loads(text, object_pairs_hook=unique)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def finding(row):
    require(isinstance(row, dict) and isinstance(row.get("path"), str)
            and type(row.get("first")) is int and type(row.get("last")) is int
            and 1 <= row["first"] <= row["last"]
            and isinstance(row.get("remedy"), str) and row["remedy"].strip(),
            "invalid finding")


def validate_cases(rows):
    require(isinstance(rows, list) and rows, "expected cases")
    result = {}
    for item in rows:
        name = item["id"]
        require(re.fullmatch(r"[a-z][a-z0-9-]*", name) and name not in result, "bad case id")
        for files in (item["before"], item["after"]):
            for path, text in files.items():
                require(re.fullmatch(r"[\w.-]+(?:/[\w.-]+)*", path)
                        and not {".", "..", ".git"}.intersection(path.lower().split("/"))
                        and isinstance(text, str), "unsafe file map")
        for seed in item["seeds"]:
            finding(seed)
            require(seed["dimension"] in DIMENSIONS and seed["path"] in item["after"],
                    "invalid seed")
        result[name] = item
    return result


def cases():
    return validate_cases(parse((HERE / "simplify-cases.json").read_text()))


def git(folder, *args):
    return subprocess.check_output(["git", "-c", "core.hooksPath=/dev/null", "-c",
                                    "commit.gpgSign=false", "-c", "user.name=Eval",
                                    "-c", "user.email=eval@example.invalid", *args], cwd=folder)


def materialize(item, folder):
    """Create only a disposable repo. Fixture paths are validated before writing."""
    validate_cases([item])
    require(not any(folder.iterdir()), "checkout must be empty")
    git(folder, "init", "-q", "-b", "main")
    for version in ("before", "after"):
        if version == "after":
            git(folder, "switch", "-qc", "feature")
            for path in item["before"].keys() - item["after"].keys():
                (folder / path).unlink()
        for path, text in item[version].items():
            target = folder / path
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_text(text)
        git(folder, "add", "-A")
        git(folder, "commit", "-q", "--allow-empty", "-m", version)

    tier = parse(subprocess.check_output(["bash", TIER, "--base", "main", "--json"], cwd=folder))
    require(tier["tier"] == item["tier"] and "diff-unreadable" not in tier["reasons"],
            "unexpected review tier")
    for seed in item["seeds"]:
        diff = git(folder, "diff", "-U0", "main...HEAD", "--", seed["path"])
        hunks = re.findall(rb"^@@ -[0-9,]+ \+(\d+)(?:,(\d+))? @@", diff, re.M)
        require(any(int(start) <= seed["first"] <= seed["last"] < int(start) + int(n or 1)
                    for start, n in hunks), "seed outside changed lines")

    # This is a closed set of hand-authored Python examples and documentation.
    # Preflight is a human judgment, so only explicitly classified code qualifies.
    changed = {p for p in item["before"].keys() | item["after"].keys()
               if item["before"].get(p) != item["after"].get(p)}
    code = sorted(p for p in changed if not p.endswith(".md"))
    if not code or item.get("substantive") is False:
        route = "skip"
    elif (item.get("substantive") is True and all(p.endswith(".py") for p in code)
          and item.get("scope") == "branch" and item.get("gated") is False
          and item.get("destructive") is False and tier["tier"] == "quick"
          and tier.get("risk") == [] and tier["files"] > 0 and not tier["excluded"]):
        route = ELIGIBLE
    else:
        route = "ordinary"
    require(route == item["route"], f"unexpected route for {item['id']}: {route}")
    patch = git(folder, "diff", "--no-color", "--full-index", "main...HEAD", "--", *code) if code else b""
    return route, patch
