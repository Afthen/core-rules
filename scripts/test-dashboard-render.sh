#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
workflow="$root/templates/update-dashboard.yml"
expected='Authoritative rules and project contract live on the default branch (`AGENTS.md`, `CORE_RULES.md`).'

# Execute the exact printf command embedded in the workflow, rather than a copied
# approximation, so shell command-substitution regressions are caught.
command_line=$(grep -F "printf '%s\n' 'Authoritative rules and project contract live on the default branch" "$workflow" | sed 's/^[[:space:]]*//')
[ -n "$command_line" ] || { echo "Dashboard notice printf command is missing." >&2; exit 1; }
actual=$(bash -c "$command_line")
[ "$actual" = "$expected" ] || {
  printf 'Dashboard notice mismatch. Expected: %s\nActual: %s\n' "$expected" "$actual" >&2
  exit 1
}
echo "Dashboard renderer shell-quoting test passed."

# Execute the exact dashboard helper functions embedded in the workflow template.
helper_source=$(awk '
  /# BEGIN DASHBOARD HELPERS/ { capture = 1; next }
  /# END DASHBOARD HELPERS/ { capture = 0; exit }
  capture { sub(/^          /, ""); print }
' "$workflow")
[ -n "$helper_source" ] || { echo "Dashboard helper block is missing." >&2; exit 1; }
eval "$helper_source"

export GITHUB_REPOSITORY="Afthen/core-rules"
hostile=$'Issue [x](javascript:alert(1)) \x60code\x60 <img src=x onerror=alert(1)> &bad;\nsecond'
actual=$(escape_markdown "$hostile")
[[ "$actual" == *'\[x\]'* ]] || { echo "Square brackets were not escaped." >&2; exit 1; }
[[ "$actual" == *'\(javascript:alert\(1\)\)'* ]] || { echo "Link destination syntax was not escaped." >&2; exit 1; }
[[ "$actual" == *'\x60code'* || "$actual" == *$'\\\x60code'* ]] || { echo "Code delimiters were not escaped." >&2; exit 1; }
[[ "$actual" == *'\<img'* && "$actual" == *'\&bad;'* ]] || { echo "HTML/entity syntax was not escaped." >&2; exit 1; }
[[ "$actual" != *$'\n'* ]] || { echo "Newlines were not normalized." >&2; exit 1; }

issue_line=$(render_issue_line 42 "https://github.com/$GITHUB_REPOSITORY/issues/42" "$hostile" "bug, [admin]")
[[ "$issue_line" == *'[#42](https://github.com/Afthen/core-rules/issues/42)'* ]] || { echo "Issue number/link projection mismatch." >&2; exit 1; }
[[ "$issue_line" == *'Labels: bug, \[admin\]'* ]] || { echo "Issue labels were not escaped." >&2; exit 1; }

if render_issue_line 42 "https://github.com/$GITHUB_REPOSITORY/issues/43" "mismatch" >/dev/null 2>&1; then
  echo "Issue URL/number mismatch was accepted." >&2
  exit 1
fi

attempts=0
gh() { attempts=$((attempts + 1)); return 1; }
sleep() { :; }
if gh_retry issue list >/dev/null 2>&1; then
  echo "Dashboard retry helper accepted a permanently failing request." >&2
  exit 1
fi
[ "$attempts" -eq 3 ] || { echo "Dashboard retry bound was not three attempts." >&2; exit 1; }

echo "Dashboard escaping, identifier, and bounded-retry tests passed."

# Ensure the live dashboard projections are sourced separately for issues and PRs,
# and that recent closed PRs are not silently omitted.
grep -Fq 'recent_closed_prs=$(gh_retry pr list --repo "$GITHUB_REPOSITORY" --state closed --limit 5' "$workflow" || {
  echo "Recent closed PR projection query is missing." >&2
  exit 1
}
grep -Fq 'echo "## Recently Closed Pull Requests"' "$workflow" || {
  echo "Recent closed PR projection section is missing." >&2
  exit 1
}
echo "Dashboard live-projection coverage test passed."
