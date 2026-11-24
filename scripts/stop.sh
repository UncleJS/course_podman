#!/usr/bin/env bash
# Stop the course viewer pod.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

usage() {
  cat <<TXT
Usage: scripts/stop.sh [-h|--help]

Stops $WEB_SERVICE and $POD_SERVICE. Already stopped is fine.
TXT
  usage_common
}
case "${1:-}" in -h|--help) usage; exit 0 ;; "") ;; *) usage >&2; exit 2 ;; esac

systemctl --user stop "$WEB_SERVICE" "$POD_SERVICE" 2>/dev/null || true
echo "Stopped $POD_NAME"
