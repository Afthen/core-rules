#!/usr/bin/env bash
set -euo pipefail

payload="${1:?usage: validate-release-environment.sh environment-response.json}"
command -v jq >/dev/null || { echo "::error::jq is required to validate environment protection rules"; exit 1; }
test -f "$payload" || { echo "::error::Environment response file does not exist: $payload"; exit 1; }

if ! jq -e '
  any(.protection_rules[]?;
    .type == "required_reviewers"
    and (.reviewers | type == "array" and length > 0)
    and .prevent_self_review == true
  )
' "$payload" >/dev/null; then
  echo "::error::rules-release must have at least one required reviewer and Prevent self-review enabled. Refusing to expose CORE_SYNC_TOKEN."
  exit 1
fi

echo "Release environment gate verified: required reviewer present; self-review prevented."
