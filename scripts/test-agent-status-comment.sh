#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export FAKE_GH_LOG="$tmp/gh.log"
export FAKE_GH_COMMENTS='[]'
export FAKE_GH_FAIL_METHOD=''
mkdir -p "$tmp/bin"
cat > "$tmp/bin/gh" <<'FAKE_GH'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >> "$FAKE_GH_LOG"
if [[ "$1" == "api" && "$2" == "--paginate" ]]; then
  printf '%s\n' "$FAKE_GH_COMMENTS"
  exit 0
fi
if [[ "$1" == "api" && "$2" == "--include" ]]; then
  if [[ "${FAKE_GH_PREVIOUS_STATE:-missing}" == "missing" ]]; then
    printf 'HTTP/2.0 404 Not Found\n\n{"message":"Not Found"}\n'
    exit 1
  fi
  printf 'HTTP/2.0 200 OK\n\n%s\n' "$FAKE_GH_PREVIOUS_BODY"
  exit 0
fi
if [[ "$1" == "api" ]]; then
  method=''
  endpoint=''
  while (($#)); do
    case "$1" in
      --method) method="$2"; shift 2 ;;
      --input) shift 2 ;;
      repos/*) endpoint="$1"; shift ;;
      *) shift ;;
    esac
  done
  payload="$(cat)"
  printf '%s\t%s\t%s\n' "$method" "$endpoint" "$payload" >> "$FAKE_GH_LOG"
  [[ "$FAKE_GH_FAIL_METHOD" != "$method" ]] || { echo "simulated API failure" >&2; exit 22; }
  printf '{"id":999}\n'
  exit 0
fi
echo "unexpected gh invocation: $*" >&2
exit 90
FAKE_GH
chmod +x "$tmp/bin/gh"
export PATH="$tmp/bin:$PATH"
body="$tmp/status.md"
printf 'Current status: implementing and verifying.\n' > "$body"
marker='<!-- authored-by:assistant | canonical-status -->'
fail() { echo "FAIL: $*" >&2; exit 1; }
pass() { echo "PASS: $*"; }
reset_log() { : > "$FAKE_GH_LOG"; }

# First use creates exactly one marked top-level comment.
reset_log
FAKE_GH_COMMENTS='[]' bash "$root/scripts/upsert-agent-status-comment.sh" example/project 42 "$body" >/dev/null
grep -q $'POST\trepos/example/project/issues/42/comments' "$FAKE_GH_LOG" || fail "first status must POST once"
grep -q "$marker" "$FAKE_GH_LOG" || fail "created body must carry canonical marker"
pass "first status creates one marked comment"

# Later execution discovers the marker and PATCHes the same comment ID.
reset_log
FAKE_GH_COMMENTS='[{"id":71,"body":"<!-- authored-by:assistant | canonical-status -->\n\nOld status"}]' bash "$root/scripts/upsert-agent-status-comment.sh" example/project 42 "$body" >/dev/null
grep -q $'PATCH\trepos/example/project/issues/comments/71' "$FAKE_GH_LOG" || fail "existing status must update by discovered ID"
! grep -q $'POST\t' "$FAKE_GH_LOG" || fail "existing status must not create another comment"
pass "subsequent execution updates the same comment ID"

# Exact match is a no-op.
reset_log
printf '%s\n' "$marker" '' 'Current status: implementing and verifying.' > "$tmp/same.md"
FAKE_GH_COMMENTS="$(jq -cn --arg body "$(cat "$tmp/same.md")" '[{id:71,body:$body}]')" bash "$root/scripts/upsert-agent-status-comment.sh" example/project 42 "$tmp/same.md" >/dev/null
! grep -Eq $'^(POST|PATCH)\t' "$FAKE_GH_LOG" || fail "no-op must not mutate GitHub"
pass "no-op status performs no write"

# Losing a remembered ID is harmless: the marker is found in the complete thread.
reset_log
FAKE_GH_COMMENTS='[{"id":88,"body":"<!-- authored-by:assistant | canonical-status -->\n\nOld status"}]' bash "$root/scripts/upsert-agent-status-comment.sh" example/project 42 "$body" >/dev/null
grep -q $'PATCH\trepos/example/project/issues/comments/88' "$FAKE_GH_LOG" || fail "marker recovery must find current ID"
pass "lost remembered ID recovers by marker"

# Duplicate canonical markers fail closed without choosing an arbitrary comment.
reset_log
if FAKE_GH_COMMENTS='[{"id":1,"body":"<!-- authored-by:assistant | canonical-status -->\nA"},{"id":2,"body":"<!-- authored-by:assistant | canonical-status -->\nB"}]' bash "$root/scripts/upsert-agent-status-comment.sh" example/project 42 "$body" >/dev/null 2>&1; then
  fail "duplicate canonical markers must fail"
fi
! grep -Eq $'^(POST|PATCH)\t' "$FAKE_GH_LOG" || fail "duplicate case must not write"
pass "duplicate markers fail closed"

# Unmarked owner-account discussion is never edited; a separate status may be created.
reset_log
FAKE_GH_COMMENTS='[{"id":7,"body":"Owner discussion without agent marker"}]' bash "$root/scripts/upsert-agent-status-comment.sh" example/project 42 "$body" >/dev/null
! grep -q 'issues/comments/7' "$FAKE_GH_LOG" || fail "unmarked discussion must never be edited"
grep -q $'POST\t' "$FAKE_GH_LOG" || fail "status creation should remain possible alongside genuine discussion"
pass "unmarked discussion remains untouched"

# A confirmed unavailable prior ID permits a traceable replacement.
reset_log
FAKE_GH_COMMENTS='[]' FAKE_GH_PREVIOUS_STATE=missing bash "$root/scripts/upsert-agent-status-comment.sh" example/project 42 "$body" 55 >/dev/null 2>&1
grep -q $'POST\trepos/example/project/issues/42/comments' "$FAKE_GH_LOG" || fail "missing prior comment should permit replacement"
grep -q 'Supersedes unavailable canonical status comment #55' "$FAKE_GH_LOG" || fail "replacement must identify prior comment"
pass "unavailable prior comment creates an explicitly superseding replacement"

# A retrievable prior ID without the marker must not be edited or replaced.
reset_log
if FAKE_GH_COMMENTS='[]' FAKE_GH_PREVIOUS_STATE=present FAKE_GH_PREVIOUS_BODY='Unmarked discussion' bash "$root/scripts/upsert-agent-status-comment.sh" example/project 42 "$body" 56 >/dev/null 2>&1; then
  fail "retrievable unmarked prior comment must fail closed"
fi
! grep -Eq $'^(POST|PATCH)\t' "$FAKE_GH_LOG" || fail "unmarked prior ID must not be mutated"
pass "retrievable unmarked comment ID fails closed"

# API edit failure never silently falls back to a duplicate POST.
reset_log
if FAKE_GH_COMMENTS='[{"id":71,"body":"<!-- authored-by:assistant | canonical-status -->\n\nOld status"}]' FAKE_GH_FAIL_METHOD=PATCH bash "$root/scripts/upsert-agent-status-comment.sh" example/project 42 "$body" >/dev/null 2>&1; then
  fail "PATCH failure must be visible"
fi
! grep -Eq $'^(POST)\t' "$FAKE_GH_LOG" || fail "PATCH failure must not create a duplicate"
pass "edit failure is surfaced without duplicate fallback"


# A status refresh may not erase an existing cumulative failure ledger.
reset_log
old_ledger="$marker

Current status: blocked.

## Failure ledger
- Attempt: old implementation; Failure: assertion mismatch; Cause: stale input; Action: replaced input."
printf '%s\\n' "$marker" '' 'Current status: progressing.' > "$tmp/without-ledger.md"
if FAKE_GH_COMMENTS="$(jq -cn --arg body "$old_ledger" '[{id:72,body:$body}]')" bash "$root/scripts/upsert-agent-status-comment.sh" example/project 42 "$tmp/without-ledger.md" >/dev/null 2>&1; then
  fail "status refresh must refuse to erase an existing failure ledger"
fi
! grep -Eq 
^(POST|PATCH)\\t' "$FAKE_GH_LOG" || fail "ledger-erasure case must not write"
pass "existing failure ledger cannot be erased by status refresh"

# Preserving the exact old ledger while refreshing status is allowed.
reset_log
printf '%s\\n' "$marker" '' 'Current status: progressing.' '' '## Failure ledger' '- Attempt: old implementation; Failure: assertion mismatch; Cause: stale input; Action: replaced input.' > "$tmp/with-ledger.md"
FAKE_GH_COMMENTS="$(jq -cn --arg body "$old_ledger" '[{id:72,body:$body}]')" bash "$root/scripts/upsert-agent-status-comment.sh" example/project 42 "$tmp/with-ledger.md" >/dev/null
grep -q 
PATCH\\trepos/example/project/issues/comments/72' "$FAKE_GH_LOG" || fail "preserved ledger should permit in-place status refresh"
pass "status refresh preserves failure ledger and patches same comment"
echo "Canonical status-comment tests passed: 11 cases."
