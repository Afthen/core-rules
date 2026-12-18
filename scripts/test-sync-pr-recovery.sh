#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export GH_CALL_LOG="$tmp/gh-calls.log"
: > "$GH_CALL_LOG"
pr_body='<!-- authored-by:assistant -->
<!-- agent-event:v1 -->
{"schemaVersion":3,"taskId":"issue-1","executionId":"exec-sync-1","eventId":"evt-sync-1","runId":"1001"}
<!-- /agent-event:v1 -->'

cat > "$tmp/gh" <<'FAKE_GH'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >> "$GH_CALL_LOG"
if [ "$1 $2" = "pr list" ]; then
  printf '%s\n' "${FAKE_PR_ROW:-}"
  exit 0
fi
if [ "$1 $2" = "pr view" ]; then
  printf '%s\n' "${FAKE_PR_BODY:-}"
  exit 0
fi
if [ "$1 $2" = "pr edit" ]; then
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

valid_body='<!-- agent-event:v1 -->
{
  "schemaVersion": 3,
  "taskId": "issue-1",
  "executionId": "exec-old",
  "eventId": "evt-old",
  "runId": "900"
}
<!-- /agent-event:v1 -->'

: > "$GH_CALL_LOG"
FAKE_PR_ROW=$'101\tOPEN\tnone\thttps://github.com/example/project/pull/101' \
FAKE_PR_BODY="$valid_body" \
  bash "$root/scripts/reopen-existing-sync-pr.sh" example/project bot/core-rules-sync-test "$pr_body" >/dev/null \
  || fail "open PR with valid event metadata should be accepted"
! grep -q 'pr reopen' "$GH_CALL_LOG" || fail "open PR must not be reopened"
! grep -q 'pr edit' "$GH_CALL_LOG" || fail "valid existing event IDs must be preserved"
pass "open PR with valid metadata preserves original event IDs"

: > "$GH_CALL_LOG"
FAKE_PR_ROW=$'102\tOPEN\tnone\thttps://github.com/example/project/pull/102' \
FAKE_PR_BODY="legacy body without event metadata" \
  bash "$root/scripts/reopen-existing-sync-pr.sh" example/project bot/core-rules-sync-test "$pr_body" >/dev/null \
  || fail "open PR missing event metadata should be repaired"
grep -q 'pr edit 102' "$GH_CALL_LOG" || fail "open PR missing metadata was not repaired"
pass "open PR missing event metadata is repaired in place"

: > "$GH_CALL_LOG"
FAKE_PR_ROW=$'103\tCLOSED\tnone\thttps://github.com/example/project/pull/103' \
FAKE_PR_BODY="legacy body without event metadata" \
  bash "$root/scripts/reopen-existing-sync-pr.sh" example/project bot/core-rules-sync-test "$pr_body" >/dev/null \
  || fail "closed unmerged PR should be reopened and repaired"
grep -q 'pr reopen 103' "$GH_CALL_LOG" || fail "closed unmerged PR was not reopened"
grep -q 'pr edit 103' "$GH_CALL_LOG" || fail "reopened PR missing metadata was not repaired"
pass "closed unmerged PR is reopened and repaired"

: > "$GH_CALL_LOG"
if FAKE_PR_ROW=$'104\tMERGED\t2026-12-04T00:00:00Z\thttps://github.com/example/project/pull/104' \
FAKE_PR_BODY="$valid_body" \
  bash "$root/scripts/reopen-existing-sync-pr.sh" example/project bot/core-rules-sync-test "$pr_body" >/dev/null 2>&1; then
  fail "merged PR must be rejected when target snapshot diverges"
fi
! grep -q 'pr reopen' "$GH_CALL_LOG" || fail "merged PR must never be reopened"
pass "merged PR is rejected without rewriting its branch"

: > "$GH_CALL_LOG"
if FAKE_PR_ROW='' FAKE_PR_BODY='' \
  bash "$root/scripts/reopen-existing-sync-pr.sh" example/project bot/core-rules-sync-test "$pr_body" >/dev/null 2>&1; then
  fail "branch without a PR must fail visibly"
fi
pass "orphaned source branch fails visibly"

: > "$GH_CALL_LOG"
if FAKE_PR_ROW=$'105\tCLOSED\tnone\thttps://github.com/example/project/pull/105' \
FAKE_PR_BODY="legacy body" FAKE_REOPEN_FAIL=1 \
  bash "$root/scripts/reopen-existing-sync-pr.sh" example/project bot/core-rules-sync-test "$pr_body" >/dev/null 2>&1; then
  fail "GitHub reopen failure must propagate"
fi
pass "GitHub reopen failure propagates"

echo "Sync PR recovery tests passed: 6 cases."
bash "$root/scripts/test-sync-target-idempotency.sh"
