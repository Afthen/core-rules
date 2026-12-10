#!/usr/bin/env bash
set -euo pipefail

target_repo="${1:?usage: sync-target.sh owner/repo}"
[[ "$target_repo" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]] || {
  echo "::error::target must be a single owner/repo value"; exit 1;
}
test -n "${GH_TOKEN:-}" || { echo "::error::CORE_SYNC_TOKEN is not configured"; exit 1; }
test -n "${RULES_COMMIT:-}" || { echo "::error::RULES_COMMIT is not configured"; exit 1; }
test -n "${SOURCE_SUBJECT:-}" || { echo "::error::SOURCE_SUBJECT is not configured"; exit 1; }
test -f "$GITHUB_WORKSPACE/CORE_RULES.md" || { echo "::error::Canonical CORE_RULES.md was not fetched"; exit 1; }

command -v gh >/dev/null || { echo "::error::GitHub CLI (gh) is required"; exit 1; }
command -v git >/dev/null || { echo "::error::Git is required"; exit 1; }
gh auth setup-git

sync_branch="bot/core-rules-sync-${RULES_COMMIT:0:12}"
work_dir=$(mktemp -d)
trap 'rm -rf "$work_dir"' EXIT
target_dir="$work_dir/target"
echo "Sync source: core-rules@$RULES_COMMIT; target: $target_repo"

git clone --depth 1 "https://github.com/$target_repo.git" "$target_dir"
default_branch=$(gh repo view "$target_repo" --json defaultBranchRef --jq '.defaultBranchRef.name')
test -n "$default_branch" || { echo "::error::Could not resolve default branch for $target_repo"; exit 1; }
git -C "$target_dir" fetch origin "$default_branch"
git -C "$target_dir" checkout -B sync-work "origin/$default_branch"

{
  echo "<!-- DERIVED FILE — DO NOT EDIT LOCALLY. Source: core-rules@$RULES_COMMIT -->"
  echo ""
  cat "$GITHUB_WORKSPACE/CORE_RULES.md"
} > "$target_dir/CORE_RULES.md"

if [ -z "$(git -C "$target_dir" status --porcelain -- CORE_RULES.md)" ]; then
  echo "$target_repo already contains this exact source snapshot."
  exit 0
fi

git -C "$target_dir" config user.name "core-rules-sync[bot]"
git -C "$target_dir" config user.email "noreply@github.com"
git -C "$target_dir" add CORE_RULES.md
if git -C "$target_dir" diff --cached --quiet; then
  echo "$target_repo has no staged CORE_RULES.md changes after normalization; skipping commit."
  exit 0
fi
git -C "$target_dir" commit -m "chore: sync CORE_RULES.md ($RULES_COMMIT)"

remote_sha=$(git -C "$target_dir" ls-remote origin "refs/heads/$sync_branch" | awk 'NR==1 {print $1}')
if [ -n "$remote_sha" ]; then
  bash "$GITHUB_WORKSPACE/scripts/reopen-existing-sync-pr.sh" "$target_repo" "$sync_branch"
  exit 0
fi

git -C "$target_dir" push origin HEAD:"refs/heads/$sync_branch"
change_summary=$(git -C "$target_dir" diff --shortstat "origin/$default_branch" HEAD -- CORE_RULES.md)
pr_title="chore: sync CORE_RULES.md ($RULES_COMMIT)"
pr_body=$(printf '<!-- authored-by:assistant -->\nDerived snapshot from core-rules at commit %s.\nSource commit subject: %s\n\nBehavior-governing file: review this diff before merging.\nChange summary: %s' "$RULES_COMMIT" "$SOURCE_SUBJECT" "$change_summary")
(
  cd "$target_dir"
  gh pr create --repo "$target_repo" --head "$sync_branch" --base "$default_branch" --title "$pr_title" --body "$pr_body"
)
