#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export GH_CALL_LOG="$tmp/gh-calls.log"
: > "$GH_CALL_LOG"

cat > "$tmp/gh" <<'FAKE_GH'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >> "$GH_CALL_LOG"
if [ "$1 $2" = "pr list" ]; then
  printf '%s\n' "${FAKE_PR_ROW:-}"
  exit 0
fi
if [ "$1 $2" = "pr reopen" ]; then
  [ "${FAKE_REOPEN_FAIL:-0}" != "1" ] || exit 8
  exit 0
fi
echo "Unexpected gh invocation: $*" >&2
exit 90
FAKE_GH
chmod +x "$tmp/gh"
export PATH="$tmp:$PATH"

fail() { echo "FAIL: $*" >&2; exit 1; }
pass() { echo "PASS: $*"; }

: > "$GH_CALL_LOG"
FAKE_PR_ROW=$'101\tOPEN\tnone\thttps://github.com/example/project/pull/101' \
  bash "$root/scripts/reopen-existing-sync-pr.sh" example/project bot/core-rules-sync-test >/dev/null \
  || fail "open PR should be accepted"
! grep -q 'pr reopen' "$GH_CALL_LOG" || fail "open PR must not be reopened"
pass "open PR is left unchanged"

: > "$GH_CALL_LOG"
FAKE_PR_ROW=$'102\tCLOSED\tnone\thttps://github.com/example/project/pull/102' \
  bash "$root/scripts/reopen-existing-sync-pr.sh" example/project bot/core-rules-sync-test >/dev/null \
  || fail "closed unmerged PR should be reopened"
grep -q 'pr reopen 102' "$GH_CALL_LOG" || fail "closed unmerged PR was not reopened"
pass "closed unmerged PR is reopened"

: > "$GH_CALL_LOG"
if FAKE_PR_ROW=$'103\tMERGED\t2026-12-04T00:00:00Z\thttps://github.com/example/project/pull/103' \
  bash "$root/scripts/reopen-existing-sync-pr.sh" example/project bot/core-rules-sync-test >/dev/null 2>&1; then
  fail "merged PR must be rejected when target snapshot diverges"
fi
! grep -q 'pr reopen' "$GH_CALL_LOG" || fail "merged PR must never be reopened"
pass "merged PR is rejected without rewriting its branch"

: > "$GH_CALL_LOG"
if FAKE_PR_ROW='' bash "$root/scripts/reopen-existing-sync-pr.sh" example/project bot/core-rules-sync-test >/dev/null 2>&1; then
  fail "branch without a PR must fail visibly"
fi
pass "orphaned source branch fails visibly"

: > "$GH_CALL_LOG"
if FAKE_PR_ROW=$'104\tCLOSED\tnone\thttps://github.com/example/project/pull/104' FAKE_REOPEN_FAIL=1 \
  bash "$root/scripts/reopen-existing-sync-pr.sh" example/project bot/core-rules-sync-test >/dev/null 2>&1; then
  fail "GitHub reopen failure must propagate"
fi
pass "GitHub reopen failure propagates"

echo "Sync PR recovery tests passed: 5 cases."

bash "$root/scripts/test-sync-target-idempotency.sh"
