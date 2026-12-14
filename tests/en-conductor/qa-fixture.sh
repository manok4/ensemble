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
  printf '{"run_id":"%s","flows":[{"id":"F1","outcome":"Pass"}]}\n' "$stamp" >"$qa_file"
  qa_summary="1 flows: 1 Pass, 0 Fail, 0 Skip; 0 bugs fixed; checks: pass; selected: [\"F1\"]; link: none: local only; page: $qa_page"
}
