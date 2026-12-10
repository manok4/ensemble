#!/usr/bin/env bash
# tests/lint/host-tool-pairing.test.sh
#
# EN33 U5. Skill prose names a host's tool for a question, a task list or a
# subagent wherever behaviour differs by host. A line that already lists the
# Claude Code and Codex tools side by side is a host table, and one that stops
# at two hosts tells an Antigravity session nothing. So each pair must carry
# Antigravity's tool on the same line:
#
#   AskUserQuestion + request_user_input  ->  ask_question
#   TaskCreate      + update_plan         ->  update_steps
#   Agent dispatch  + spawn_agent         ->  invoke_subagent
#
# A line naming only the Codex tool is Codex-specific detail (a CLI version, a
# code block for that host) and is left alone.

set -u
SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
REPO_ROOT="$(cd "$SELF_DIR/../.." && pwd)"
. "$REPO_ROOT/tests/lib/assert.sh"
TEST_NAME="host tool names pair across all three hosts"

pairing_gaps() {  # <skills-root> -> one "file:line: missing <tool>" per gap
  python3 -I - "$1" <<'PY'
import glob, os, re, sys
root = sys.argv[1]
rules = [
    (re.compile(r"`AskUserQuestion`"), re.compile(r"`request_user_input`"), "ask_question"),
    (re.compile(r"`TaskCreate"), re.compile(r"`update_plan`"), "update_steps"),
    (re.compile(r"`Agent`|subagent_type"), re.compile(r"`spawn_agent`"), "invoke_subagent"),
]
files = sorted(glob.glob(os.path.join(root, "*", "SKILL.md")) + glob.glob(os.path.join(root, "*", "references", "*.md")))
for f in files:
    with open(f, encoding="utf-8") as fh:
        for n, line in enumerate(fh, 1):
            for claude, codex, agy in rules:
                if claude.search(line) and codex.search(line) and f"`{agy}" not in line:
                    print(f"{os.path.relpath(f, os.path.dirname(root))}:{n}: missing {agy}")
PY
}

gaps=$(pairing_gaps "$REPO_ROOT/skills")
assert_eq "" "$gaps" "every line naming the Claude Code and Codex tool names Antigravity's"

# Negative controls: the check must fail, by file and line, when a pairing is lost.
WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT INT TERM HUP
mkdir -p "$WORK/skills/en-fix" "$WORK/skills/en-simplify"
sed 's/, `ask_question` on Antigravity//' "$REPO_ROOT/skills/en-fix/SKILL.md" > "$WORK/skills/en-fix/SKILL.md"
line=$(grep -n '`request_user_input` on Codex' "$WORK/skills/en-fix/SKILL.md" | head -1 | cut -d: -f1)
assert_contains "$(pairing_gaps "$WORK/skills")" "skills/en-fix/SKILL.md:$line: missing ask_question" \
  "dropping ask_question from en-fix is caught by file and line"
sed 's/, `invoke_subagent` on Antigravity//' "$REPO_ROOT/skills/en-simplify/SKILL.md" > "$WORK/skills/en-simplify/SKILL.md"
assert_contains "$(pairing_gaps "$WORK/skills")" "skills/en-simplify/SKILL.md" "dropping invoke_subagent from en-simplify is caught"

report
