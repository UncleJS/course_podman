#!/usr/bin/env bash
# SPDX-License-Identifier: CC-BY-NC-SA-4.0
# Copyright (C) 2026 UncleJS
# Build (or rebuild) the course viewer image from the repo's Containerfile.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
cd "$ROOT_DIR"

usage() {
  cat <<TXT
Usage: scripts/build.sh [-h|--help]

Builds $IMAGE from the Containerfile at the repo root.
TXT
  usage_common
}
case "${1:-}" in -h|--help) usage; exit 0 ;; "") ;; *) usage >&2; exit 2 ;; esac

podman build --pull=missing --layers=false --build-arg "BASE_IMAGE=$BASE_IMAGE" --label "$REPO_LABEL" -t "$IMAGE" -f Containerfile .
echo "Built $IMAGE"
