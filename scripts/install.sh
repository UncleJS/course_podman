#!/usr/bin/env bash
# SPDX-License-Identifier: CC-BY-NC-SA-4.0
# Copyright (C) 2026 UncleJS
# Check prerequisites, build the image, install the Quadlet units for the course viewer.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
cd "$ROOT_DIR"

usage() {
  cat <<TXT
Usage: scripts/install.sh [-h|--help]

Checks rootless Podman and the systemd user session, builds $IMAGE,
renders quadlet/* into $UNIT_DIR (names suffixed with JOB, port shifted by
PORT_OFFSET) and runs systemctl --user daemon-reload. Start it with scripts/start.sh.
TXT
  usage_common
}
case "${1:-}" in -h|--help) usage; exit 0 ;; "") ;; *) usage >&2; exit 2 ;; esac

command -v podman >/dev/null || { echo "podman is not installed" >&2; exit 1; }
[[ "$(podman info --format '{{.Host.Security.Rootless}}')" == "true" ]] \
  || { echo "podman must run rootless (as your user, without sudo)" >&2; exit 1; }
systemctl --user show-environment >/dev/null 2>&1 \
  || { echo "no systemd user session (systemctl --user) available" >&2; exit 1; }

"$ROOT_DIR/scripts/build.sh"

mkdir -p "$UNIT_DIR"
for src in "${SRC_UNITS[@]}"; do
  dest="$UNIT_DIR/$(unit_name "$src")"
  sed -e "s/\b${BASE_NAME}\b/${NAME}/g" \
      -e "s/^PublishPort=127\.0\.0\.1:${WEB_PORT_BASE}:/PublishPort=${WEB_BIND}:${WEB_PORT}:/" \
      "$UNIT_SRC_DIR/$src" > "$dest"
  echo "Installed $dest"
done
systemctl --user daemon-reload
echo "Installed. Start with: ${JOB:+JOB=$JOB PORT_OFFSET=$PORT_OFFSET }scripts/start.sh"
