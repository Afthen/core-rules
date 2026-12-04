#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
bash "$root/scripts/test-dashboard-notice.sh"
bash "$root/scripts/test-dashboard-escaping.sh"
bash "$root/scripts/test-dashboard-retry.sh"
