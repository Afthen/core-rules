#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
workflow="$root/.github/workflows/sync-rules.yml"

fail() { echo "FAIL: $*" >&2; exit 1; }
pass() { echo "PASS: $*"; }

grep -Fq 'fetch_file AGENTS.md "$approval"' "$workflow" || fail "preflight must fetch canonical AGENTS.md at the workflow SHA"
grep -Fq 'bash "$approval_helper" "$approval"' "$workflow" || fail "preflight must validate the owner-recorded approval"
grep -Fq 'needs: verify-standing-approval' "$workflow" || fail "privileged job must depend on the approval preflight"
grep -Fq 'environment: rules-sync' "$workflow" || fail "privileged job must use the dedicated environment"
grep -Fq 'test -n "$GH_TOKEN"' "$workflow" || fail "sync must fail when the environment token is absent"

if grep -Eq 'gh api .*environments/' "$workflow"; then
  fail "preflight must not introspect environment settings with GITHUB_TOKEN"
fi
if grep -Eq '^[[:space:]]*actions:[[:space:]]*read[[:space:]]*$' "$workflow"; then
  fail "preflight must not request Actions read permission for unsupported environment inspection"
fi
if grep -Fq 'validate-sync-environment.sh' "$workflow"; then
  fail "retired environment API validator must not be wired into the workflow"
fi
pass "preflight uses only the canonical approval gate; GitHub enforces the rules-sync environment boundary"
echo "Sync preflight boundary tests passed: 8 assertions."
