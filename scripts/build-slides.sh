#!/usr/bin/env bash
# SPDX-License-Identifier: CC-BY-NC-SA-4.0
# Copyright (C) 2026 UncleJS
# Generate the ODP slide decks using a Podman container only:
# no host python/pip, no bind mounts (named-volume staging).
# odfpy is installed inside the throwaway container, never on the host.
# Output: slides/*.odp (one per module + intro/closing + combined deck)
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
cd "$ROOT_DIR"

usage() {
  cat <<TXT
Usage: scripts/build-slides.sh [-h|--help]

Regenerates slides/*.odp from the SLIDES list in scripts/build_slides.py.

Runs in $PYTHON_IMAGE with odfpy==$ODFPY_VERSION installed inside the
container. The script is staged in the named volume $SLIDES_VOLUME, which is
removed on exit.
TXT
}
case "${1:-}" in -h|--help) usage; exit 0 ;; "") ;; *) usage >&2; exit 2 ;; esac

OUT_DIR="$ROOT_DIR/slides"
VOLUME=$SLIDES_VOLUME

mkdir -p "$OUT_DIR"

cleanup() {
  podman rm -f --ignore "$SLIDES_STAGE" "$SLIDES_EXTRACT" >/dev/null 2>&1 || true
  podman volume rm -f "$VOLUME" >/dev/null 2>&1 || true
}
trap cleanup EXIT
cleanup

# Stage the build script into a named volume (no bind mounts).
podman volume create --label "$REPO_LABEL" "$VOLUME" >/dev/null
podman create --name "$SLIDES_STAGE" --label "$REPO_LABEL" -v "$VOLUME":/work "$PYTHON_IMAGE" true >/dev/null
podman cp "$ROOT_DIR/scripts" "$SLIDES_STAGE":/work/
podman rm "$SLIDES_STAGE" >/dev/null

# Build all decks inside the container.
podman run --rm -v "$VOLUME":/work -w /work -e "ODFPY_VERSION=$ODFPY_VERSION" "$PYTHON_IMAGE" \
  sh -ec 'pip install --quiet --root-user-action=ignore "odfpy==$ODFPY_VERSION" && python3 scripts/build_slides.py slides'

# Extract the generated .odp files back out of the volume.
podman create --name "$SLIDES_EXTRACT" --label "$REPO_LABEL" -v "$VOLUME":/work "$PYTHON_IMAGE" true >/dev/null
podman cp "$SLIDES_EXTRACT":/work/slides/. "$OUT_DIR/"

printf 'Wrote ODP decks to: %s\n' "$OUT_DIR"
