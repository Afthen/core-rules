#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

fail() { echo "FAIL: $*" >&2; exit 1; }
pass() { echo "PASS: $*"; }

cat > "$tmp/protected.json" <<'EOF'
{"protection_rules":[{"type":"required_reviewers","prevent_self_review":true,"reviewers":[{"type":"User","reviewer":{"login":"reviewer"}}]}]}
EOF
bash "$root/scripts/validate-release-environment.sh" "$tmp/protected.json" >/dev/null   || fail "valid reviewer protection must pass"
pass "required reviewer plus self-review prevention passes"

cat > "$tmp/no-reviewer.json" <<'EOF'
{"protection_rules":[{"type":"required_reviewers","prevent_self_review":true,"reviewers":[]}]}
EOF
if bash "$root/scripts/validate-release-environment.sh" "$tmp/no-reviewer.json" >/dev/null 2>&1; then fail "empty reviewer list must fail"; fi
pass "empty reviewer list fails closed"

cat > "$tmp/self-review.json" <<'EOF'
{"protection_rules":[{"type":"required_reviewers","prevent_self_review":false,"reviewers":[{"type":"User","reviewer":{"login":"reviewer"}}]}]}
EOF
if bash "$root/scripts/validate-release-environment.sh" "$tmp/self-review.json" >/dev/null 2>&1; then fail "self-review must be prevented"; fi
pass "self-review-enabled environment fails closed"

cat > "$tmp/no-protection.json" <<'EOF'
{"protection_rules":[{"type":"wait_timer","wait_timer":5}]}
EOF
if bash "$root/scripts/validate-release-environment.sh" "$tmp/no-protection.json" >/dev/null 2>&1; then fail "wait timer alone must fail"; fi
pass "wait timer without a reviewer fails closed"

cat > "$tmp/no-rules.json" <<'EOF'
{"protection_rules":[]}
EOF
if bash "$root/scripts/validate-release-environment.sh" "$tmp/no-rules.json" >/dev/null 2>&1; then fail "missing protection rules must fail"; fi
pass "missing protection rules fail closed"

echo "Release environment gate tests passed: 5 cases."
