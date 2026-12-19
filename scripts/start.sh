#!/usr/bin/env bash
# SPDX-License-Identifier: CC-BY-NC-SA-4.0
# Copyright (C) 2026 UncleJS
# Start the course viewer pod and print its URL.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
cd "$ROOT_DIR"

usage() {
  cat <<TXT
Usage: scripts/start.sh [-h|--help]

Starts $POD_SERVICE and $WEB_SERVICE (run scripts/install.sh first).
TXT
  usage_common
}
case "${1:-}" in -h|--help) usage; exit 0 ;; "") ;; *) usage >&2; exit 2 ;; esac

systemctl --user start "$POD_SERVICE" "$WEB_SERVICE"
echo "Course viewer: http://$WEB_BIND:$WEB_PORT/"
