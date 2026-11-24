#!/usr/bin/env bash
# Stop, then start the course viewer pod.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

usage() {
  cat <<TXT
Usage: scripts/restart.sh [-h|--help]

Runs scripts/stop.sh, then scripts/start.sh.
TXT
  usage_common
}
case "${1:-}" in -h|--help) usage; exit 0 ;; "") ;; *) usage >&2; exit 2 ;; esac

"$ROOT_DIR/scripts/stop.sh"
"$ROOT_DIR/scripts/start.sh"
