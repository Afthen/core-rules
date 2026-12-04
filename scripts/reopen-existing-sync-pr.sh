#!/usr/bin/env bash
set -euo pipefail

target_repo="${1:?usage: reopen-existing-sync-pr.sh owner/repo branch}"
sync_branch="${2:?usage: reopen-existing-sync-pr.sh owner/repo branch}"

# Return one tab-delimited record from gh itself; avoid a separate jq runtime dependency.
existing_pr=$(gh pr list --repo "$target_repo" --head "$sync_branch" --state all \
  --json number,state,mergedAt,url \
  --jq 'if length == 0 then "" else .[0] | [.number, .state, (.mergedAt // "none"), .url] | @tsv end')

if [ -z "$existing_pr" ]; then
  echo "::error::The source-specific sync branch exists without a matching PR; refusing to rewrite or delete it."
  exit 1
fi

IFS=$'\t' read -r pr_number pr_state merged_at pr_url <<< "$existing_pr"

if [ "$pr_state" = "OPEN" ]; then
  echo "A PR for this exact source snapshot is already open: $pr_url"
  exit 0
fi

if [ "$pr_state" = "CLOSED" ] && [ "$merged_at" = "none" ]; then
  gh pr reopen "$pr_number" --repo "$target_repo"
  echo "Reopened the existing unmerged sync PR #$pr_number for this exact source snapshot."
  exit 0
fi

if [ "$pr_state" = "MERGED" ] || [ "$merged_at" != "none" ]; then
  echo "::error::The source-specific branch belongs to an already merged PR, but the target file still differs from this snapshot. Refusing to rewrite history; reconcile the target's later change before retrying."
  exit 1
fi

echo "::error::Unexpected PR state '$pr_state' for $pr_url; refusing to alter the existing branch."
exit 1
