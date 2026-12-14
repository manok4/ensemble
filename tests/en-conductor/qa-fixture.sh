# Reproduce the files and one-line report from a successful browser run.
qa_fixture() {
  local stamp
  # Leave room for a distinct filesystem timestamp after the dispatch row.
  sleep 0.02
  stamp=$(date -u +%Y%m%dT%H%M%SZ)
  qa_dir="$(pwd -P)/.test-output/qa/$stamp"
  mkdir -p "$qa_dir"
  qa_page="$qa_dir/index.html"
  qa_file="$qa_dir/flows.json"
  printf '<html>Cart</html>\n' >"$qa_page"
  printf '{"run_id":"%s","flows":[{"id":"B1","outcome":"Pass","expected":"Cart total","observed":"13","expected_value":"13"}]}\n' "$stamp" >"$qa_file"
  qa_summary="1 flows: 1 Pass, 0 Fail, 0 Skip; 0 bugs fixed; checks: pass; selected: [\"B1\"]; link: none: local only; page: $qa_page"
}

# Each independent scenario starts with its own worktree-local assessment.
export ENSEMBLE_QA_BASE=HEAD
qa_check() {
  local helper
  helper="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../skills/en-conductor/scripts" && pwd)/ensemble-browser-check"
  "$helper" "$1" --base HEAD "${@:2}" >/dev/null || exit 1
}
qa_isolated() {
  local store
  store=$(git rev-parse --git-path ensemble/browser) || exit 1
  if [ -d "$store" ]; then mv "$store" "$(mktemp -d "$store.XXXXXX")/previous" || exit 1; fi
  qa_check record <<<'{"reason":"logging only","required":{}}'
}
qa_required() {
  qa_check record <<<'{"reason":"cart","required":{"B1":"Cart total"}}'
  while [ -e ".test-output/qa/$(date -u +%Y%m%dT%H%M%SZ)" ]; do sleep 0.1; done
  qa_check begin
  qa_fixture
}
