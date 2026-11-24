#!/usr/bin/env bash
# SPDX-License-Identifier: CC-BY-NC-SA-4.0
# Copyright (C) 2026 UncleJS
# Shared names and ports for the course_podman lifecycle scripts. Source it, don't run it.
#
# Host ports: this repo owns the registered range 10120-10129 (00_repoMan registry).
#   10120-10128  lab exercises in modules/ and examples/ (learners publish these by hand)
#   10129        course viewer pod (this file, quadlet/course-podman.pod)
# Ports inside containers are not part of the range.
#
# Parallel instances: JOB=<slug> suffixes every name with -<slug>, and PORT_OFFSET=<n>
# (default 0) is added to every published host port.

COURSE_PORT_RANGE=10120-10129

ROOT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)

JOB=${JOB:-}
PORT_OFFSET=${PORT_OFFSET:-0}
if [[ -n "$JOB" && ! "$JOB" =~ ^[a-z0-9][a-z0-9-]*$ ]]; then
  echo "JOB must be lowercase letters, digits and dashes: '$JOB'" >&2
  exit 2
fi
if [[ ! "$PORT_OFFSET" =~ ^(0|[1-9][0-9]{0,4})$ ]]; then
  echo "PORT_OFFSET must be a non-negative integer without leading zeros: '$PORT_OFFSET'" >&2
  exit 2
fi
SUFFIX=${JOB:+-$JOB}

# Names as written in quadlet/ (the source); install.sh renders them with SUFFIX.
BASE_NAME=course-podman
NAME=${BASE_NAME}${SUFFIX}
POD_NAME=$NAME
WEB_NAME=${NAME}-web
IMAGE=localhost/${NAME}-web:latest
BASE_IMAGE=docker.io/nginxinc/nginx-unprivileged:stable-alpine
REPO_LABEL=io.github.unclejs.repo=course_podman

# Course viewer: loopback only, it is a local reading aid.
WEB_BIND=127.0.0.1
WEB_PORT_BASE=10129
WEB_PORT=$((WEB_PORT_BASE + PORT_OFFSET))
if (( WEB_PORT > 65535 )); then
  echo "PORT_OFFSET=$PORT_OFFSET pushes the viewer port past 65535" >&2
  exit 2
fi
WEB_CONTAINER_PORT=8080

UNIT_SRC_DIR=$ROOT_DIR/quadlet
UNIT_DIR=${XDG_CONFIG_HOME:-$HOME/.config}/containers/systemd
SRC_UNITS=(course-podman.pod course-podman-web.container)
POD_SERVICE=${NAME}-pod.service
WEB_SERVICE=${WEB_NAME}.service

# Installed unit file name for a source unit name (course-podman.pod -> course-podman-<job>.pod).
unit_name() { printf '%s\n' "${1/#$BASE_NAME/$NAME}"; }

# Staging names used by build-course-pdf.sh / build-slides.sh (unsuffixed, removed by their own traps).
BUILD_VOLUMES=(course-build-pdf course-build-slides)
BUILD_CONTAINERS=(course-pdf-stage course-pdf-extract course-slides-stage course-slides-extract)
BUILD_IMAGES=(docker.io/library/python:3-alpine docker.io/pandoc/latex:latest)

usage_common() {
  cat <<'TXT'
Environment:
  JOB=<slug>        run a separate instance; every name gets the suffix -<slug>
  PORT_OFFSET=<n>   add n to every published host port (default 0)
TXT
}
