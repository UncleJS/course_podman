#!/usr/bin/env bash
# SPDX-License-Identifier: CC-BY-NC-SA-4.0
# Copyright (C) 2026 UncleJS
# Stop the course viewer and remove everything this repo created to build and run it.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
cd "$ROOT_DIR"

usage() {
  cat <<TXT
Usage: scripts/uninstall.sh [--purge] [--remove-quadlets] [-h|--help]

Stops the services, removes the container, the pod, the image $IMAGE and its
dangling build layers, and the unused base image. With JOB set, only that job's
instance is removed and the shared base/build images are kept.

  --purge            also remove volumes (this repo defines none for the viewer;
                     leftover build staging volumes are removed)
  --remove-quadlets  also remove the installed units from $UNIT_DIR
TXT
  usage_common
}

purge=0 remove_quadlets=0
for arg in "$@"; do
  case "$arg" in
    -h|--help) usage; exit 0 ;;
    --purge) purge=1 ;;
    --remove-quadlets) remove_quadlets=1 ;;
    *) usage >&2; exit 2 ;;
  esac
done

units=("$WEB_SERVICE" "$POD_SERVICE")
systemctl --user stop "${units[@]}" 2>/dev/null || true
systemctl --user reset-failed "${units[@]}" 2>/dev/null || true

podman rm -f --ignore "$WEB_NAME" >/dev/null
podman pod rm -f --ignore "$POD_NAME" >/dev/null
podman rmi --ignore "$IMAGE" >/dev/null 2>&1 || echo "Kept $IMAGE (still in use)"
podman image prune -f --filter "label=$REPO_LABEL" >/dev/null

if [[ -z "$JOB" ]]; then
  # Leftovers of the PDF/slide build scripts (normally removed by their own traps).
  podman rm -f --ignore "${BUILD_CONTAINERS[@]}" >/dev/null
  # Pulled base/build images: removed unless something else still uses them.
  for img in "$BASE_IMAGE" "${BUILD_IMAGES[@]}"; do
    podman image exists "$img" || continue
    podman rmi "$img" >/dev/null 2>&1 && echo "Removed $img" \
      || echo "Kept $img (used by another container or image)"
  done
else
  echo "Kept shared base image $BASE_IMAGE (job instance)"
fi

if (( purge )); then
  if [[ -z "$JOB" ]]; then
    podman volume rm -f --ignore "${BUILD_VOLUMES[@]}" >/dev/null
    echo "Purged build staging volumes (the viewer has no volumes)"
  else
    echo "Nothing to purge: a job instance has no volumes"
  fi
else
  echo "Kept volumes (none defined for the viewer; use --purge for build leftovers)"
fi

if (( remove_quadlets )); then
  for src in "${SRC_UNITS[@]}"; do rm -f "$UNIT_DIR/$(unit_name "$src")"; done
  systemctl --user daemon-reload
  echo "Removed Quadlet units from $UNIT_DIR"
else
  echo "Kept Quadlet units in $UNIT_DIR (they do not autostart; use --remove-quadlets to remove them)"
fi

# Leftover check, filtered to this instance's exact names (the viewer creates no network, secret or volume).
left=()
podman container exists "$WEB_NAME" && left+=("container $WEB_NAME")
podman pod exists "$POD_NAME" && left+=("pod $POD_NAME")
podman image exists "$IMAGE" && left+=("image $IMAGE")
podman network exists "$NAME" && left+=("network $NAME")
podman secret exists "$NAME" 2>/dev/null && left+=("secret $NAME")
if (( purge )); then
  podman volume exists "$NAME" && left+=("volume $NAME")
  if [[ -z "$JOB" ]]; then
    for v in "${BUILD_VOLUMES[@]}"; do podman volume exists "$v" && left+=("volume $v"); done
  fi
fi
if [[ -z "$JOB" ]]; then
  for c in "${BUILD_CONTAINERS[@]}"; do podman container exists "$c" && left+=("container $c"); done
fi
if (( remove_quadlets )); then
  for src in "${SRC_UNITS[@]}"; do
    [[ -e "$UNIT_DIR/$(unit_name "$src")" ]] && left+=("unit $UNIT_DIR/$(unit_name "$src")")
  done
fi

if (( ${#left[@]} )); then
  printf 'Leftovers:\n' >&2
  printf '  %s\n' "${left[@]}" >&2
  exit 1
fi
echo "Uninstalled $NAME: nothing left"
