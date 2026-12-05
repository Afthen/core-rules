#!/usr/bin/env bash
set -euo pipefail

environment_payload="${1:?usage: validate-sync-environment.sh environment.json branch-policies.json}"
policies_payload="${2:?usage: validate-sync-environment.sh environment.json branch-policies.json}"
command -v jq >/dev/null || { echo "::error::jq is required to validate rules-sync environment protection"; exit 1; }
test -f "$environment_payload" || { echo "::error::rules-sync environment response is missing"; exit 1; }
test -f "$policies_payload" || { echo "::error::rules-sync deployment branch policies response is missing"; exit 1; }

if ! jq -e '
  .deployment_branch_policy.custom_branch_policies == true
  and .deployment_branch_policy.protected_branches == false
  and all(.protection_rules[]?; .type != "required_reviewers")
' "$environment_payload" >/dev/null; then
  echo "::error::rules-sync must use custom deployment branch policies and must not require reviewers. Refusing to expose CORE_SYNC_TOKEN."
  exit 1
fi

if ! jq -e '
  .total_count == 1
  and (.branch_policies | type == "array" and length == 1)
  and .branch_policies[0].name == "main"
' "$policies_payload" >/dev/null; then
  echo "::error::rules-sync must allow exactly the main branch and no other deployment branch or tag. Refusing to expose CORE_SYNC_TOKEN."
  exit 1
fi

echo "rules-sync environment verified: main-only deployment branch policy; no required-reviewer pause."
