#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin" "$tmp/workspace"
printf 'canonical rules\n' > "$tmp/workspace/CORE_RULES.md"
printf 'example/project issue-42 issue-42\n' > "$tmp/workspace/repos.txt"
export GITHUB_WORKSPACE="$tmp/workspace"
export GH_TOKEN="test-token"
export RULES_COMMIT="0123456789abcdef"
export SOURCE_SUBJECT="test source"
export GITHUB_RUN_ID="1001"
export GITHUB_RUN_ATTEMPT="1"
export FAKE_GH_LOG="$tmp/gh.log"
: > "$FAKE_GH_LOG"
export FAKE_GIT_LOG="$tmp/git.log"
: > "$FAKE_GIT_LOG"

cat > "$tmp/bin/gh" <<'FAKE_GH'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >> "$FAKE_GH_LOG"
if [[ "$1 $2" == "repo view" ]]; then
  printf 'main\n'
fi
FAKE_GH

cat > "$tmp/bin/git" <<'FAKE_GIT'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >> "$FAKE_GIT_LOG"
if [[ "$1" == "clone" ]]; then
  mkdir -p "$5"
  exit 0
fi
if [[ "$1" == "-C" ]]; then
  shift 2
  case "$1" in
    status)
      printf ' M CORE_RULES.md\n'
      ;;
    diff)
      if [[ "$*" == *"--shortstat"* ]]; then
        printf " 1 file changed, 1 insertion(+), 1 deletion(-)\\n"
        exit 0
      fi
      [[ "${FAKE_STAGED_DIFF:-0}" == "1" ]] && exit 1
      exit 0
      ;;
    ls-remote)
      exit 0
      ;;
    *)
      exit 0
      ;;
  esac
fi
exit 0
FAKE_GIT
chmod +x "$tmp/bin/gh" "$tmp/bin/git"
export PATH="$tmp/bin:$PATH"

fail() { echo "FAIL: $*" >&2; exit 1; }
pass() { echo "PASS: $*"; }

# Boundary: add produces no staged diff (e.g. clean-filter/normalization result).
: > "$FAKE_GIT_LOG"
FAKE_STAGED_DIFF=0 bash "$root/scripts/sync-target.sh" example/project >/dev/null \
  || fail "empty staged diff should exit successfully"
! grep -q 'commit ' "$FAKE_GIT_LOG" || fail "empty staged diff must not attempt a commit"
! grep -q 'push ' "$FAKE_GIT_LOG" || fail "empty staged diff must not push a branch"
pass "empty staged diff skips commit and push"

# Positive path: a real staged diff must continue through commit and push.
: > "$FAKE_GIT_LOG"
FAKE_STAGED_DIFF=1 bash "$root/scripts/sync-target.sh" example/project >/dev/null \
  || fail "non-empty staged diff should continue successfully"
grep -q 'commit ' "$FAKE_GIT_LOG" || fail "non-empty staged diff must be committed"
grep -q 'push ' "$FAKE_GIT_LOG" || fail "non-empty staged diff must be pushed"
grep -q 'agent-event:v1' "$FAKE_GH_LOG" || fail "generated PR body must contain an event envelope"
grep -q '"schemaVersion": 3' "$FAKE_GH_LOG" || fail "generated PR body must use schemaVersion 3"
grep -q '"taskId": "issue-42"' "$FAKE_GH_LOG" || fail "generated PR body must use the registry task ID"
grep -q '"runId": "1001"' "$FAKE_GH_LOG" || fail "generated PR body must include the native workflow run ID"
! grep -q 'occurredAt' "$FAKE_GH_LOG" || fail "generated PR body must not duplicate a manual timestamp"
pass "non-empty staged diff creates a timestamp-free, source-correlated PR"

echo "Sync target idempotency tests passed: 2 cases."
