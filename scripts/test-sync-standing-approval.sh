#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

fail() { echo "FAIL: $*" >&2; exit 1; }
pass() { echo "PASS: $*"; }

cat > "$tmp/valid.md" <<'EOF'
# AGENTS.md
## 5. Standing Approvals
Owner-edited only. The agent must never add or change entries.
<!-- standing-approval: automatic-core-rules-snapshot-sync -->
- **Automatic CORE_RULES snapshot PR fan-out:** Standing approval for the canonical `.github/workflows/sync-rules.yml` workflow to publish the exact canonical `CORE_RULES.md` snapshot, identified by its source commit SHA and prefixed only with the generated source-provenance header, to source-specific non-default branches in the repositories listed in `repos.txt`; it may create, update, or reopen reviewable pull requests for those branches. This covers the narrowly scoped derived-file branch writes under I-10(d) and registered cross-repository fan-out under I-10(f). It does not authorize writes to target default branches, merges or auto-merge, edits to canonical `CORE_RULES.md`, `AGENTS.md`, or any `.github/workflows/` file, or changes to secrets, tokens, permissions, branch protection, or repository settings. Every target change remains a reviewable pull request.
## 6. Verification
Checks.
EOF
bash "$root/scripts/validate-sync-standing-approval.sh" "$tmp/valid.md" >/dev/null || fail "exact owner-recorded standing approval must pass"
pass "exact bounded approval in the root Standing Approvals section passes"

cat > "$tmp/no-marker.md" <<'EOF'
## 5. Standing Approvals
- **Automatic CORE_RULES snapshot PR fan-out:** Standing approval for the canonical `.github/workflows/sync-rules.yml` workflow to publish the exact canonical `CORE_RULES.md` snapshot, identified by its source commit SHA and prefixed only with the generated source-provenance header, to source-specific non-default branches in the repositories listed in `repos.txt`; it may create, update, or reopen reviewable pull requests for those branches. This covers the narrowly scoped derived-file branch writes under I-10(d) and registered cross-repository fan-out under I-10(f). It does not authorize writes to target default branches, merges or auto-merge, edits to canonical `CORE_RULES.md`, `AGENTS.md`, or any `.github/workflows/` file, or changes to secrets, tokens, permissions, branch protection, or repository settings. Every target change remains a reviewable pull request.
## 6. Verification
EOF
if bash "$root/scripts/validate-sync-standing-approval.sh" "$tmp/no-marker.md" >/dev/null 2>&1; then fail "missing approval marker must fail"; fi
pass "missing marker fails closed"

cat > "$tmp/outside-section.md" <<'EOF'
<!-- standing-approval: automatic-core-rules-snapshot-sync -->
## 5. Standing Approvals
- **Automatic CORE_RULES snapshot PR fan-out:** Standing approval for the canonical `.github/workflows/sync-rules.yml` workflow to publish the exact canonical `CORE_RULES.md` snapshot, identified by its source commit SHA and prefixed only with the generated source-provenance header, to source-specific non-default branches in the repositories listed in `repos.txt`; it may create, update, or reopen reviewable pull requests for those branches. This covers the narrowly scoped derived-file branch writes under I-10(d) and registered cross-repository fan-out under I-10(f). It does not authorize writes to target default branches, merges or auto-merge, edits to canonical `CORE_RULES.md`, `AGENTS.md`, or any `.github/workflows/` file, or changes to secrets, tokens, permissions, branch protection, or repository settings. Every target change remains a reviewable pull request.
## 6. Verification
EOF
if bash "$root/scripts/validate-sync-standing-approval.sh" "$tmp/outside-section.md" >/dev/null 2>&1; then fail "marker outside the owner section must fail"; fi
pass "marker outside the designated section fails closed"

cat > "$tmp/broadened.md" <<'EOF'
## 5. Standing Approvals
<!-- standing-approval: automatic-core-rules-snapshot-sync -->
- **Automatic CORE_RULES snapshot PR fan-out:** Standing approval for the canonical `.github/workflows/sync-rules.yml` workflow to publish the exact canonical `CORE_RULES.md` snapshot, identified by its source commit SHA and prefixed only with the generated source-provenance header, to source-specific non-default branches in the repositories listed in `repos.txt`; it may create, update, or reopen reviewable pull requests for those branches. This covers the narrowly scoped derived-file branch writes under I-10(d) and registered cross-repository fan-out under I-10(f). It does not authorize writes to target default branches, merges or auto-merge, edits to canonical `CORE_RULES.md`, `AGENTS.md`, or any `.github/workflows/` file, or changes to secrets, tokens, permissions, branch protection, or repository settings. Every target change remains a reviewable pull request. This also authorizes merges.
## 6. Verification
EOF
if bash "$root/scripts/validate-sync-standing-approval.sh" "$tmp/broadened.md" >/dev/null 2>&1; then fail "broadened approval text must fail"; fi
pass "broadened approval text fails closed"

cat > "$tmp/no-section.md" <<'EOF'
## 5. Other
<!-- standing-approval: automatic-core-rules-snapshot-sync -->
- **Automatic CORE_RULES snapshot PR fan-out:** Standing approval for the canonical `.github/workflows/sync-rules.yml` workflow to publish the exact canonical `CORE_RULES.md` snapshot, identified by its source commit SHA and prefixed only with the generated source-provenance header, to source-specific non-default branches in the repositories listed in `repos.txt`; it may create, update, or reopen reviewable pull requests for those branches. This covers the narrowly scoped derived-file branch writes under I-10(d) and registered cross-repository fan-out under I-10(f). It does not authorize writes to target default branches, merges or auto-merge, edits to canonical `CORE_RULES.md`, `AGENTS.md`, or any `.github/workflows/` file, or changes to secrets, tokens, permissions, branch protection, or repository settings. Every target change remains a reviewable pull request.
EOF
if bash "$root/scripts/validate-sync-standing-approval.sh" "$tmp/no-section.md" >/dev/null 2>&1; then fail "missing Standing Approvals section must fail"; fi
pass "missing owner-controlled section fails closed"

echo "Sync standing-approval tests passed: 5 cases."
