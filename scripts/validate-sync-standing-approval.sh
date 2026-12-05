#!/usr/bin/env bash
set -euo pipefail

payload="${1:?usage: validate-sync-standing-approval.sh canonical-AGENTS.md}"
test -f "$payload" || { echo "::error::Canonical AGENTS.md file does not exist: $payload"; exit 1; }

section="$(awk '
  /^## 5[.] Standing Approvals[[:space:]]*$/ { in_section = 1; found = 1; next }
  /^## [0-9]+[.]/ && in_section { in_section = 0 }
  in_section { print }
  END { if (!found) exit 2 }
' "$payload")" || {
  echo "::error::AGENTS.md has no readable root Standing Approvals section."
  exit 1
}

marker='<!-- standing-approval: automatic-core-rules-snapshot-sync -->'
expected='- **Automatic CORE_RULES snapshot PR fan-out:** Standing approval for the canonical `.github/workflows/sync-rules.yml` workflow to publish the exact canonical `CORE_RULES.md` snapshot, identified by its source commit SHA and prefixed only with the generated source-provenance header, to source-specific non-default branches in the repositories listed in `repos.txt`; it may create, update, or reopen reviewable pull requests for those branches. This covers the narrowly scoped derived-file branch writes under I-10(d) and registered cross-repository fan-out under I-10(f). It does not authorize writes to target default branches, merges or auto-merge, edits to canonical `CORE_RULES.md`, `AGENTS.md`, or any `.github/workflows/` file, or changes to secrets, tokens, permissions, branch protection, or repository settings. Every target change remains a reviewable pull request.'

if ! grep -Fqx -- "$marker" <<< "$section"; then
  echo "::error::The owner-recorded automatic CORE_RULES snapshot standing-approval marker is missing from AGENTS.md §5."
  exit 1
fi

if ! grep -Fqx -- "$expected" <<< "$section"; then
  echo "::error::AGENTS.md §5 does not contain the exact bounded automatic CORE_RULES snapshot approval. Refusing to expose CORE_SYNC_TOKEN."
  exit 1
fi

echo "Standing approval verified: registered-target derived snapshots only; PR-only; no default-branch writes or merges."
