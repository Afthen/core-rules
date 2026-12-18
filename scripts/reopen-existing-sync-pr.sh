#!/usr/bin/env bash
set -euo pipefail

target_repo="${1:?usage: reopen-existing-sync-pr.sh owner/repo branch pr_body}"
sync_branch="${2:?usage: reopen-existing-sync-pr.sh owner/repo branch pr_body}"
pr_body="${3:?usage: reopen-existing-sync-pr.sh owner/repo branch pr_body}"

# Return one tab-delimited record from gh itself; avoid a separate jq runtime dependency.
existing_pr=$(gh pr list --repo "$target_repo" --head "$sync_branch" --state all \
  --json number,state,mergedAt,url \
  --jq 'if length == 0 then "" else .[0] | [.number, .state, (.mergedAt // "none"), .url] | @tsv end')

if [ -z "$existing_pr" ]; then
  echo "::error::The source-specific sync branch exists without a matching PR; refusing to rewrite or delete it."
  exit 1
fi

IFS=$'\t' read -r pr_number pr_state merged_at pr_url <<< "$existing_pr"

ensure_event_metadata() {
  local current_body
  current_body=$(gh pr view "$pr_number" --repo "$target_repo" --json body --jq '.body')
  if printf '%s' "$current_body" | grep -Fq '<!-- agent-event:v1 -->' &&
     printf '%s' "$current_body" | grep -Fq '"schemaVersion": 3' &&
     printf '%s' "$current_body" | grep -Fq '"taskId":' &&
     printf '%s' "$current_body" | grep -Fq '"executionId":' &&
     printf '%s' "$current_body" | grep -Fq '"eventId":' &&
     printf '%s' "$current_body" | grep -Fq '"runId":' &&
     ! printf '%s' "$current_body" | grep -Eq '"occurredAt"|"Occurred-At"'; then
    echo "Existing sync PR already has timestamp-free schemaVersion 3 event identity; preserving its original event IDs."
  else
    gh pr edit "$pr_number" --repo "$target_repo" --body "$pr_body"
    echo "Repaired the existing sync PR description with timestamp-free schemaVersion 3 event identity."
  fi
}

if [ "$pr_state" = "OPEN" ]; then
  ensure_event_metadata
  echo "A PR for this exact source snapshot is open: $pr_url"
  exit 0
fi

if [ "$pr_state" = "CLOSED" ] && [ "$merged_at" = "none" ]; then
  gh pr reopen "$pr_number" --repo "$target_repo"
  ensure_event_metadata
  echo "Reopened the existing unmerged sync PR #$pr_number for this exact source snapshot."
  exit 0
fi

if [ "$pr_state" = "MERGED" ] || [ "$merged_at" != "none" ]; then
  echo "::error::The source-specific branch belongs to an already merged PR, but the target file still differs from this snapshot. Refusing to rewrite history; reconcile the target's later change before retrying."
  exit 1
fi

echo "::error::Unexpected PR state '$pr_state' for $pr_url; refusing to alter the existing branch."
exit 1
