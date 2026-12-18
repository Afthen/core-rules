#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
# shellcheck source=select-sync-targets.sh
source "$root/scripts/select-sync-targets.sh"

fail() { echo "FAIL: $*" >&2; exit 1; }
pass() { echo "PASS: $*"; }

cat > "$tmp/targets.txt" <<'EOF'
# Comment and surrounding whitespace are permitted.
example/one issue-1 issue-1

  example/two Afthen/core-rules:116 Afthen/core-rules:116  # Inline comment
EOF

load_sync_targets "$tmp/targets.txt"
[ "${#SYNC_TARGETS[@]}" -eq 2 ] || fail "empty selection must resolve every registered target"
[ "${SYNC_TARGETS[0]}" = "example/one" ] || fail "first registry entry order must be preserved"
[ "${SYNC_TARGETS[1]}" = "example/two" ] || fail "second registry entry order must be preserved"
[ "${SYNC_TASK_IDS[example/one]}" = "issue-1" ] || fail "local task identity must be preserved"
[ "${SYNC_TASK_REFERENCES[example/one]}" = "issue-1" ] || fail "local task reference must be preserved"
[ "${SYNC_TASK_IDS[example/two]}" = "Afthen/core-rules:116" ] || fail "external canonical task identity must be preserved"
[ "${SYNC_TASK_REFERENCES[example/two]}" = "Afthen/core-rules:116" ] || fail "external canonical task reference must be preserved"
pass "all registered targets and local/external task identities are preserved"

load_sync_targets "$tmp/targets.txt" "example/two"
[ "${#SYNC_TARGETS[@]}" -eq 1 ] && [ "${SYNC_TARGETS[0]}" = "example/two" ] || fail "a selected target must resolve only itself"
pass "manual selection resolves exactly one registered target"

if load_sync_targets "$tmp/targets.txt" "example/unknown" 2>/dev/null; then fail "unregistered target must be rejected"; fi
pass "unregistered target is rejected"

printf '%s\n' 'example/one issue-1 issue-1' 'example/one issue-1 issue-1' > "$tmp/duplicate.txt"
if load_sync_targets "$tmp/duplicate.txt" 2>/dev/null; then fail "duplicate target must be rejected"; fi
pass "duplicate target entries are rejected"

printf '%s\n' 'not-a-repository issue-1 issue-1' > "$tmp/invalid.txt"
if load_sync_targets "$tmp/invalid.txt" 2>/dev/null; then fail "malformed owner/repo must be rejected"; fi
pass "malformed owner/repo is rejected"

printf '%s\n' 'example/one issue-1 issue-2' > "$tmp/mismatched-local.txt"
if load_sync_targets "$tmp/mismatched-local.txt" 2>/dev/null; then fail "mismatched local task reference must be rejected"; fi
pass "mismatched local task reference is rejected"

printf '%s\n' 'example/one Afthen/core-rules:116 Afthen/core-rules:117' > "$tmp/mismatched-external.txt"
if load_sync_targets "$tmp/mismatched-external.txt" 2>/dev/null; then fail "mismatched external task reference must be rejected"; fi
pass "mismatched external task reference is rejected"

printf '%s\n' 'example/one' > "$tmp/missing-metadata.txt"
if load_sync_targets "$tmp/missing-metadata.txt" 2>/dev/null; then fail "missing task metadata must be rejected"; fi
pass "missing task metadata is rejected"

printf '%s\n' 'example/one issue-1 issue-1 extra' > "$tmp/extra.txt"
if load_sync_targets "$tmp/extra.txt" 2>/dev/null; then fail "extra registry fields must be rejected"; fi
pass "extra registry fields are rejected"

: > "$tmp/empty.txt"
if load_sync_targets "$tmp/empty.txt" 2>/dev/null; then fail "empty registry must be rejected"; fi
pass "empty registry is rejected"

[ "${#SYNC_TARGETS[@]}" -eq 0 ] || fail "failed selections must leave no selected targets"
echo "Sync target selection tests passed: 10 cases."
