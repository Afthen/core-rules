#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
workflow="$root/templates/update-dashboard.yml"
# Execute the exact dashboard helper functions embedded in the workflow template.
helper_source=$(awk '
  /# BEGIN DASHBOARD HELPERS/ { capture = 1; next }
  /# END DASHBOARD HELPERS/ { capture = 0; exit }
  capture { sub(/\r$/, ""); sub(/^          /, ""); print }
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

pr_line=$(render_pr_line 43 "https://github.com/$GITHUB_REPOSITORY/pull/43" "$hostile" "feature/[admin]")
[[ "$pr_line" == *'[#43](https://github.com/Afthen/core-rules/pull/43)'* ]] || { echo "PR number/link projection mismatch." >&2; exit 1; }
[[ "$pr_line" == *'feature/\\[admin\\]'* ]] || { echo "PR branch name was not escaped." >&2; exit 1; }
if render_pr_line 43 "https://github.com/$GITHUB_REPOSITORY/pull/44" "mismatch" "branch" >/dev/null 2>&1; then
  echo "PR URL/number mismatch was accepted." >&2
  exit 1
fi

echo "Dashboard Markdown escaping and identifier tests passed."
