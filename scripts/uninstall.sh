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
dangling build layers, leftover PDF/slide build containers and staging volumes
(build leftovers, not data), and the pinned base/build images unless something
else still uses them. With JOB set, only that job's instance is removed and the
shared base/build images and build staging are kept.

At the end it lists everything labelled $REPO_LABEL and exits non-zero
if anything of this instance remains.

  --purge            also remove volumes (the viewer defines none; removes any
                     volume named $NAME)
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

kept_images=()
if [[ -z "$JOB" ]]; then
  # Leftovers of the PDF/slide build scripts (normally removed by their own traps).
  # They are build staging, not data, so they go by default.
  podman rm -f --ignore "${BUILD_CONTAINERS[@]}" >/dev/null
  podman volume rm -f "${BUILD_VOLUMES[@]}" >/dev/null
  # Pulled base/build images: removed unless something else still uses them.
  for img in "$BASE_IMAGE" "${BUILD_IMAGES[@]}" "${LEGACY_IMAGES[@]}"; do
    podman image exists "$img" || continue
    if podman rmi "$img" >/dev/null 2>&1; then
      echo "Removed $img"
    else
      kept_images+=("$img")
      echo "Kept $img (used by another container or image)"
    fi
  done
else
  echo "Kept shared base/build images and build staging (job instance)"
fi

if (( purge )); then
  # The viewer defines no volumes; remove any volume carrying this instance's name.
  podman volume rm -f "$NAME" >/dev/null
  echo "Purged volumes of $NAME (the viewer defines none)"
else
  echo "Kept volumes (the viewer defines none; use --purge to remove any named $NAME)"
fi

if (( remove_quadlets )); then
  for src in "${SRC_UNITS[@]}"; do rm -f "$UNIT_DIR/$(unit_name "$src")"; done
  systemctl --user daemon-reload
  echo "Removed Quadlet units from $UNIT_DIR"
else
  echo "Kept Quadlet units in $UNIT_DIR (they do not autostart; use --remove-quadlets to remove them)"
fi

# Leftover check. Names that belong to this instance; the build staging belongs to the
# unsuffixed instance only. "<none>:<none>" covers dangling layers of the labelled build.
own=("$WEB_NAME" "$POD_NAME" "${POD_NAME}-infra" "$IMAGE" "<none>:<none>")
[[ -z "$JOB" ]] && own+=("${BUILD_CONTAINERS[@]}" "${BUILD_VOLUMES[@]}")
(( purge )) && own+=("$NAME")
is_own() {
  local n
  for n in "${own[@]}"; do [[ "$1" == "$n" ]] && return 0; done
  return 1
}

left=() others=()
# Usage: scan <kind> <podman list command printing one name per line>
scan() {
  local kind=$1 n
  shift
  while IFS= read -r n; do
    [[ -n "$n" ]] || continue
    if is_own "$n"; then left+=("$kind $n"); else others+=("$kind $n"); fi
  done < <("$@" 2>/dev/null || true)
}
scan container podman ps -a --filter "label=$REPO_LABEL" --format '{{.Names}}'
scan pod podman pod ls --filter "label=$REPO_LABEL" --format '{{.Name}}'
scan image podman images --filter "label=$REPO_LABEL" --format '{{.Repository}}:{{.Tag}}'
scan volume podman volume ls --filter "label=$REPO_LABEL" --format '{{.Name}}'
scan network podman network ls --filter "label=$REPO_LABEL" --format '{{.Name}}'

# Exact-name checks catch anything created without the label (older builds, manual runs).
add_left() { local item; for item in "${left[@]}"; do [[ "$item" == "$1" ]] && return; done; left+=("$1"); }
podman container exists "$WEB_NAME" && add_left "container $WEB_NAME"
podman pod exists "$POD_NAME" && add_left "pod $POD_NAME"
podman image exists "$IMAGE" && add_left "image $IMAGE"
podman network exists "$NAME" && add_left "network $NAME"
podman secret exists "$NAME" 2>/dev/null && add_left "secret $NAME"
(( purge )) && podman volume exists "$NAME" && add_left "volume $NAME"
if [[ -z "$JOB" ]]; then
  for c in "${BUILD_CONTAINERS[@]}"; do podman container exists "$c" && add_left "container $c"; done
  for v in "${BUILD_VOLUMES[@]}"; do podman volume exists "$v" && add_left "volume $v"; done
fi

# Base/build images: a failure only when this run should have removed them (no JOB,
# and podman did not refuse because something still uses them).
for img in "$BASE_IMAGE" "${BUILD_IMAGES[@]}" "${LEGACY_IMAGES[@]}"; do
  podman image exists "$img" || continue
  in_use=0
  for k in "${kept_images[@]}"; do [[ "$k" == "$img" ]] && in_use=1; done
  if [[ -z "$JOB" ]] && (( ! in_use )); then
    add_left "image $img"
  else
    if [[ -n "$JOB" ]]; then why="shared with the main instance"; else why="in use elsewhere"; fi
    echo "Note: $img is still present ($why)"
  fi
done

if (( remove_quadlets )); then
  for src in "${SRC_UNITS[@]}"; do
    [[ -e "$UNIT_DIR/$(unit_name "$src")" ]] && add_left "unit $UNIT_DIR/$(unit_name "$src")"
  done
fi

if (( ${#others[@]} )); then
  printf 'Note: other instances of this repo still exist (not removed, not counted):\n'
  printf '  %s\n' "${others[@]}"
fi
if (( ${#left[@]} )); then
  printf 'Leftovers:\n' >&2
  printf '  %s\n' "${left[@]}" >&2
  exit 1
fi
echo "Uninstalled $NAME: nothing left"
