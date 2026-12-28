# Put a trail written before the QA stage was retired into the current repo, and
# print its path. tests/fixtures/conductor-qa-trails/ holds what the last script
# with that stage wrote for QA passed, skipped, failed and logged with no
# `browser-verified:` prefix, each beside its `next --json` and `next --json --resume`.
QA_TRAILS="$(cd "$(dirname "${BASH_SOURCE[0]}")/../fixtures/conductor-qa-trails" && pwd)"
old_qa_trail() { # <passed|skipped|failed|unprefixed>
  local dir file
  dir="$(git rev-parse --absolute-git-dir)/ensemble/conductor"
  file="$dir/20261201T000000Z-1.tsv"
  rm -rf "$dir" && mkdir -p "$dir" || return 1
  sed "s/@HEAD@/$(git rev-parse HEAD)/; s/@BRANCH@/$(git branch --show-current)/" \
    "$QA_TRAILS/$1.tsv" >"$file" || return 1
  printf '%s\n' "$file"
}
