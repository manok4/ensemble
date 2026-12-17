# Sourced by tests that run ./setup without --quiet, whose closing smoke test
# calls every host CLI on PATH. With a scratch HOME the real ones are signed out:
# agy waits about 60s for a sign-in on each run, and any of them could spend
# tokens. These stubs accept everything and do nothing.
#
#   stub_host_clis <dir>   writes claude, codex and agy there and puts it first on PATH
stub_host_clis() {
  local name
  mkdir -p "$1"
  for name in claude codex agy; do
    printf '#!/bin/sh\nexit 0\n' > "$1/$name"
    chmod +x "$1/$name"
  done
  PATH="$1:$PATH"; export PATH
}
