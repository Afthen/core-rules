#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
workflow="$root/templates/update-dashboard.yml"
expected='Authoritative rules and project contract live on the default branch (`AGENTS.md`, `CORE_RULES.md`).'

# Execute the exact printf command embedded in the workflow, rather than a copied
# approximation, so shell command-substitution regressions are caught.
command_line=$(grep -F "printf '%s\n' 'Authoritative rules and project contract live on the default branch" "$workflow" | sed 's/\r$//' | sed 's/^[[:space:]]*//')
[ -n "$command_line" ] || { echo "Dashboard notice printf command is missing." >&2; exit 1; }
actual=$(bash -c "$command_line")
[ "$actual" = "$expected" ] || {
  printf 'Dashboard notice mismatch. Expected: %s\nActual: %s\n' "$expected" "$actual" >&2
  exit 1
}
echo "Dashboard renderer shell-quoting test passed."
