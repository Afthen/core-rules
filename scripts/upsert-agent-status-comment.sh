#!/usr/bin/env bash
# Upsert the one mutable canonical status comment for an issue or pull request.
# Requires gh, jq, and flock. GitHub issue-comment APIs are used for both issues and PRs.
set -euo pipefail

usage() {
  echo "Usage: $0 <owner/repo> <issue-or-pr-number> <status-body-file> [previous-comment-id]" >&2
  exit 64
}
[[ $# -ge 3 && $# -le 4 ]] || usage
repo="$1"
number="$2"
body_file="$3"
previous_id="${4:-}"
[[ "$repo" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]] || usage
[[ "$number" =~ ^[1-9][0-9]*$ ]] || usage
[[ -f "$body_file" ]] || { echo "Status body file does not exist: $body_file" >&2; exit 66; }
[[ -z "$previous_id" || "$previous_id" =~ ^[1-9][0-9]*$ ]] || usage
command -v gh >/dev/null || { echo "gh is required" >&2; exit 69; }
command -v jq >/dev/null || { echo "jq is required" >&2; exit 69; }
command -v flock >/dev/null || { echo "flock is required for per-host serialization" >&2; exit 69; }

marker='<!-- authored-by:assistant | canonical-status -->'
status="$(cat "$body_file")"
if [[ "$status" == "$marker"* ]]; then
  desired="$status"
else
  desired="$marker"$'\n\n'"$status"
fi
comments_url="repos/$repo/issues/$number/comments?per_page=100"
lock_key="${repo//\//_}-$number"
lock_file="${TMPDIR:-/tmp}/agent-status-$lock_key.lock"
exec 9>"$lock_file"
flock 9

comments="$(gh api --paginate "$comments_url")"
matches="$(printf '%s\n' "$comments" | jq -s --arg marker "$marker" '[add // [] | .[] | select((.body // "") | startswith($marker))]')"
count="$(jq 'length' <<<"$matches")"

write_comment() {
  local method="$1" endpoint="$2" body="$3"
  jq -n --arg body "$body" '{body:$body}' |
    gh api --method "$method" "$endpoint" --input -
}

extract_failure_ledger() {
  awk '
    /^## Failure ledger[[:space:]]*$/ { in_ledger=1 }
    in_ledger && /^## / && $0 !~ /^## Failure ledger[[:space:]]*$/ { exit }
    in_ledger { print }
  '
}

protect_failure_ledger() {
  local current_body="$1" desired_body="$2"
  local prior_ledger
  prior_ledger="$(printf '%s\\n' "$current_body" | extract_failure_ledger)"
  [[ -z "$prior_ledger" ]] && return 0
  if [[ "$desired_body" != *"$prior_ledger"* ]]; then
    echo "Refusing to replace canonical status: desired body would erase or rewrite the existing cumulative failure ledger. Preserve its exact entries under '## Failure ledger' and append resolution/supersession notes." >&2
    return 7
  fi
}

if (( count > 1 )); then
  echo "Found $count canonical-status comments on $repo#$number; refusing to guess which one is authoritative." >&2
  exit 3
fi

if (( count == 1 )); then
  comment_id="$(jq -r '.[0].id' <<<"$matches")"
  current="$(jq -r '.[0].body // ""' <<<"$matches")"
  [[ "$comment_id" =~ ^[1-9][0-9]*$ ]] || { echo "Canonical status comment has no valid ID" >&2; exit 4; }
  protect_failure_ledger "$current" "$desired"
  if [[ "$current" == "$desired" ]]; then
    echo "unchanged comment_id=$comment_id"
    exit 0
  fi
  write_comment PATCH "repos/$repo/issues/comments/$comment_id" "$desired" >/dev/null
  echo "updated comment_id=$comment_id"
  exit 0
fi

if [[ -n "$previous_id" ]]; then
  # Marker lookup is primary. A supplied prior ID is used only to distinguish a
  # verified missing/deleted canonical comment from a first-time creation.
  if previous_response="$(gh api --include "repos/$repo/issues/comments/$previous_id" 2>&1)"; then
    previous_body="$(printf '%s\n' "$previous_response" | sed -n '/^{/,$p' | jq -r '.body // ""')"
    if [[ "$previous_body" == "$marker"* ]]; then
      protect_failure_ledger "$previous_body" "$desired"
    if [[ "$previous_body" == "$desired" ]]; then
        echo "unchanged comment_id=$previous_id"
        exit 0
      fi
      write_comment PATCH "repos/$repo/issues/comments/$previous_id" "$desired" >/dev/null
      echo "updated comment_id=$previous_id"
      exit 0
    fi
    echo "Previous comment ID is retrievable but does not carry the canonical-status marker; refusing to edit it." >&2
    exit 5
  fi
  if ! grep -Eq '^HTTP/[0-9.]+ 404 ' <<<"$previous_response"; then
    echo "Could not verify previous comment ID; refusing replacement." >&2
    exit 6
  fi
  desired="$marker"$'\n\n'"Supersedes unavailable canonical status comment #$previous_id."$'\n\n'"$status"
  echo "Previous canonical comment #$previous_id is unavailable; creating a replacement." >&2
fi

write_comment POST "repos/$repo/issues/$number/comments" "$desired" >/dev/null
echo "created canonical status comment"
