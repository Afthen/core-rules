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

attempts=0
gh() { attempts=$((attempts + 1)); return 1; }
sleep() { :; }
if gh_retry issue list >/dev/null 2>&1; then
  echo "Dashboard retry helper accepted a permanently failing request." >&2
  exit 1
fi
[ "$attempts" -eq 3 ] || { echo "Dashboard retry bound was not three attempts." >&2; exit 1; }

attempts=0
gh() {
  attempts=$((attempts + 1))
  if [ "$attempts" -eq 3 ]; then printf 'recovered\n'; return 0; fi
  return 1
}
result_file=$(mktemp)
gh_retry issue list > "$result_file"
result=$(cat "$result_file")
rm -f "$result_file"
[ "$attempts" -eq 3 ] && [ "$result" = "recovered" ] || {
  echo "Dashboard retry helper did not recover on the final allowed attempt." >&2
  exit 1
}

echo "Dashboard bounded-retry test passed."
