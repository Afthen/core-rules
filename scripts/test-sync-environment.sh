#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

fail() { echo "FAIL: $*" >&2; exit 1; }
pass() { echo "PASS: $*"; }

cat > "$tmp/env.json" <<'EOF'
{"deployment_branch_policy":{"protected_branches":false,"custom_branch_policies":true},"protection_rules":[]}
EOF
cat > "$tmp/main-only.json" <<'EOF'
{"total_count":1,"branch_policies":[{"id":1,"name":"main"}]}
EOF
bash "$root/scripts/validate-sync-environment.sh" "$tmp/env.json" "$tmp/main-only.json" >/dev/null || fail "main-only unreviewed environment must pass"
pass "exactly main is allowed without a required-reviewer pause"

cat > "$tmp/unrestricted.json" <<'EOF'
{"deployment_branch_policy":null,"protection_rules":[]}
EOF
if bash "$root/scripts/validate-sync-environment.sh" "$tmp/unrestricted.json" "$tmp/main-only.json" >/dev/null 2>&1; then fail "unrestricted deployment policy must fail"; fi
pass "unrestricted environment fails closed"

cat > "$tmp/multiple.json" <<'EOF'
{"total_count":2,"branch_policies":[{"id":1,"name":"main"},{"id":2,"name":"release/*"}]}
EOF
if bash "$root/scripts/validate-sync-environment.sh" "$tmp/env.json" "$tmp/multiple.json" >/dev/null 2>&1; then fail "additional deployment branch must fail"; fi
pass "additional deployment branches fail closed"

cat > "$tmp/reviewers.json" <<'EOF'
{"deployment_branch_policy":{"protected_branches":false,"custom_branch_policies":true},"protection_rules":[{"type":"required_reviewers","reviewers":[{"type":"User","reviewer":{"login":"reviewer"}}]}]}
EOF
if bash "$root/scripts/validate-sync-environment.sh" "$tmp/reviewers.json" "$tmp/main-only.json" >/dev/null 2>&1; then fail "required reviewer gate must fail unattended configuration"; fi
pass "required reviewers fail closed for unattended sync"

cat > "$tmp/wrong-branch.json" <<'EOF'
{"total_count":1,"branch_policies":[{"id":1,"name":"release/*"}]}
EOF
if bash "$root/scripts/validate-sync-environment.sh" "$tmp/env.json" "$tmp/wrong-branch.json" >/dev/null 2>&1; then fail "main must be the only allowed branch"; fi
pass "a branch rule that does not match main fails closed"

cat > "$tmp/protected-branches.json" <<'EOF'
{"deployment_branch_policy":{"protected_branches":true,"custom_branch_policies":false},"protection_rules":[]}
EOF
if bash "$root/scripts/validate-sync-environment.sh" "$tmp/protected-branches.json" "$tmp/main-only.json" >/dev/null 2>&1; then fail "protected-branches mode must fail exact main-only policy"; fi
pass "protected-branches-only mode fails closed"

echo "Sync environment tests passed: 6 cases."
