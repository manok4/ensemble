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


SUITES = {"original": "simplify-cases.json", "application": "simplify-application.json"}


def cases(suite="original", batch=None):
    items = validate_cases(parse((HERE / SUITES[suite]).read_text()))
    if batch is not None:
        # Include excluded routes and unfinished attempts, even before recording.
        for arm in batch.glob("*/*/*"):
            if arm.is_dir():
                require(arm.parent.parent.name in items, "attempt outside selected suite")
    return items


def git(folder, *args):
    return subprocess.check_output(["git", "-c", "core.hooksPath=/dev/null", "-c",
                                    "commit.gpgSign=false", "-c", "user.name=Eval",
                                    "-c", "user.email=eval@example.invalid", *args], cwd=folder)


def materialize(item, folder, *, suite="original"):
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
    # Application sessions have no file tools. Include the helpers they can reuse.
    context = ["--unified=100"] if suite == "application" else []
    patch = git(folder, "diff", "--no-color", "--full-index", *context,
                "main...HEAD", "--", *code) if code else b""
    return route, patch


def encode(obj):
    return json.dumps(obj, sort_keys=True, separators=(",", ":"), allow_nan=False).encode()


def save(path, obj):
    with path.open("xb") as f:
        f.write(encode(obj) + b"\n")


def tree(folder):
    """Include deletions, extra files, permissions, symlinks and Git state."""
    require(folder.is_dir() and not folder.is_symlink(), "missing checkout")
    entries = []
    for p in sorted(folder.rglob("*")):
        if p.is_symlink():
            raise ValueError("unexpected symlink")
        require(p.is_dir() or p.is_file(), "unexpected file type")
        entries.append([str(p.relative_to(folder)), p.stat().st_mode,
                        digest(p.read_bytes()) if p.is_file() else None])
    return digest(encode(entries))


CONTRACT = """
Output one JSON object only. For this trial use the assigned dimension names
in lowercase as keys, each exactly once. Each value is a list of findings
with exactly path (relative file), first and last (inclusive new-file line
numbers, starting at 1), and remedy (specific behavior-preserving edit).
Use [] for a dimension with no findings. Do not wrap JSON in Markdown.
"""


def prompts(patch):
    lines = SKILL.read_text().splitlines()
    rubrics = []
    for number, dim in enumerate(DIMENSIONS, 1):
        prefix = f"- **Dimension {number} "
        rule, = [s.strip() for s in lines if s.strip().startswith(prefix)]
        require(dim.capitalize() + ":**" in rule, "unexpected rubric")
        rubrics.append(rule)
    common = ("Review this full branch patch read-only. Preserve output, errors, side effects "
              "and ordering for every input. No project instruction files in this fixture.\n"
              + patch.decode() + "\n")
    combined = (HERE / "simplify-combined.md").read_text()
    return {"control": [common + r + CONTRACT for r in rubrics],
            "candidate": [common + combined + "\n".join(rubrics) + CONTRACT]}
