# SPDX-License-Identifier: CC-BY-NC-SA-4.0
# Copyright (C) 2026 UncleJS
# Course viewer: serves the course files read-only over HTTP on port 8080 inside the pod.
# Pinned base; scripts/build.sh passes BASE_IMAGE from scripts/common.sh, this default matches it.
ARG BASE_IMAGE=docker.io/nginxinc/nginx-unprivileged:1.30-alpine
FROM ${BASE_IMAGE}
LABEL io.github.unclejs.repo=course_podman \
      org.opencontainers.image.title="course_podman viewer" \
      org.opencontainers.image.licenses="CC-BY-NC-SA-4.0"
COPY site/default.conf /etc/nginx/conf.d/default.conf
COPY site/index.html /usr/share/nginx/html/index.html
COPY *.md /usr/share/nginx/html/
COPY modules/ /usr/share/nginx/html/modules/
COPY cheatsheets/ /usr/share/nginx/html/cheatsheets/
COPY examples/ /usr/share/nginx/html/examples/
COPY dist/ /usr/share/nginx/html/dist/
COPY slides/ /usr/share/nginx/html/slides/
EXPOSE 8080
