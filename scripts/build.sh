#!/usr/bin/env bash
# Build (or rebuild) the course viewer image from the repo's Containerfile.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

usage() {
  cat <<TXT
Usage: scripts/build.sh [-h|--help]

Builds $IMAGE from the Containerfile at the repo root.
TXT
  usage_common
}
case "${1:-}" in -h|--help) usage; exit 0 ;; "") ;; *) usage >&2; exit 2 ;; esac

cd "$ROOT_DIR"
podman build --pull=missing --label "$REPO_LABEL" -t "$IMAGE" -f Containerfile .
echo "Built $IMAGE"
