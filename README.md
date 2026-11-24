# Podman Zero-to-Expert Course

This is a course-in-a-repo for taking a learner from zero container knowledge to running rootless Podman services with systemd (Quadlet), with strong security and troubleshooting fundamentals.

[![CC BY-NC-SA 4.0](https://img.shields.io/badge/License-CC%20BY--NC--SA%204.0-lightgrey)](LICENSE.md)
[![RHEL 10](https://img.shields.io/badge/platform-RHEL%2010-red)](https://access.redhat.com/products/red-hat-enterprise-linux)
[![Podman](https://img.shields.io/badge/Podman-rootless-purple)](https://podman.io)

<a id="table-of-contents"></a>

## Table of Contents

- [How To Use This Repo](#how-to-use-this-repo)
- [Structure](#structure)
- [Safety](#safety)
- [Conventions](#conventions)
- [Ports](#ports)
- [Course Viewer and Scripts](#course-viewer-and-scripts)
- [Suggested Pacing](#suggested-pacing)
- [License](#license)

## How To Use This Repo

- Read the modules in `modules/` in order.
- Do the labs as you go; each module includes a small checklist.
- Keep everything rootless unless the module explicitly says otherwise.

[↑ Go to TOC](#table-of-contents)

## Structure

- `COURSE_OUTLINE.md`: the full syllabus and learning goals
- `MODULES.md`: reading order
- `modules/`: lesson content (Markdown)
- `cheatsheets/`: quick references (see below)
- `examples/`: example YAML and unit files
- `ASSESSMENTS.md`: practical exams and rubrics (Exam A after Module 10, Exam B after the capstone)
- `GLOSSARY.md`: terms used across the modules
- `FAQ.md`: common gotchas and fast fixes

Module numbering:

- `00`–`14`: the core sequence, read in order.
- `11a`: an add-on to Module 11 (secrets with Quadlet + systemd).
- `80`: the capstone project; `90`: an optional elective/survey. The gaps are intentional — they separate the core sequence from the capstone and electives.

Suggested path:

- Start with `modules/00-setup.md`
- Continue in numeric order
- After Module 10, sit Exam A in `ASSESSMENTS.md`
- After Module 80, sit Exam B
- Keep `GLOSSARY.md` open when a term is new

Cheatsheets (use alongside the modules, and as a post-course reference):

- [`cheatsheets/podman-cli.md`](cheatsheets/podman-cli.md): everyday `podman` commands (pairs with Modules 02–03)
- [`cheatsheets/rootless.md`](cheatsheets/rootless.md): rootless-specific paths, ranges, and gotchas (Modules 00–01, 05–06)
- [`cheatsheets/quadlet.md`](cheatsheets/quadlet.md): Quadlet unit keys and systemd workflow (Modules 11/11a, 14)
- [`cheatsheets/security.md`](cheatsheets/security.md): hardening flags and SELinux labels (Module 12)
- [`cheatsheets/troubleshooting.md`](cheatsheets/troubleshooting.md): symptom → diagnosis → fix tables (Module 13)

[↑ Go to TOC](#table-of-contents)

## Safety

- Prefer rootless Podman.
- Never put secret material in images, unit files, or logs.
- If you are on a shared system, treat this repo's lab values as examples only.

[↑ Go to TOC](#table-of-contents)

## Conventions

- Secrets are delivered as files mounted at runtime (not environment variables).
- Production baseline uses rootless Podman + systemd user services (Quadlet-first).

[↑ Go to TOC](#table-of-contents)

## Ports

This repo owns the host port range **10120-10129** (recorded as `COURSE_PORT_RANGE` in [`scripts/common.sh`](scripts/common.sh)). Every lab and the course viewer stay inside it, so the course does not collide with other services on the same host. Ports inside containers (`80`, `8080`, `3000`, ...) are unchanged.

| Host port | Used by |
|-----------|---------|
| `10120` | Default lab port: Modules 02, 06, 07, 08, 09, 12, 13; `examples/kube/webpod.yaml` (Module 10) |
| `10121` | Second lab port: `examples/quadlet/hello-nginx.container` (Module 11), loopback demo and Pattern A `api` sketch (Module 06), log pod (Module 07), port-conflict fix `svc2` (Module 13) |
| `10122` | Capstone Adminer `examples/quadlet/cap-adminer.container` (loopback); interface-bind demo (Module 06) |
| `10123` | `examples/quadlet/autoupdate-nginx.container` (Module 14); multi-port demo (Module 06) |
| `10124` | `examples/quadlet/webpod.yaml` (Module 10); UDP/TCP demo (Module 06) |
| `10125` | `hello-go` and `svc-lab` image labs (Module 08) |
| `10126` | Multi-service stack Adminer, `examples/stack/stack.sh` (Module 09) |
| `10127` | Pod-on-network demo (Module 06), `generate kube` demo (Module 10), `hello-bun` (Module 08) |
| `10128` | Local registry (Module 03), second port of the multi-port demo (Module 06) |
| `10129` | Course viewer pod (`quadlet/course-podman.pod`, `127.0.0.1` only) |

Labs that run at the same time use different ports. A lab's cleanup step frees its ports before a later lab reuses them. Databases are never published.

[↑ Go to TOC](#table-of-contents)

## Course Viewer and Scripts

The repo ships a small read-only web viewer for the course files: rootless Podman, managed by Quadlet (`quadlet/course-podman.pod` and `quadlet/course-podman-web.container`, image built from the root `Containerfile`). It serves the modules, cheatsheets, lab files, the PDF and the slide decks at `http://127.0.0.1:10129/`. The units have no `[Install]` section, so the viewer runs only when you start it.

```bash
scripts/install.sh    # check rootless Podman + systemd user session, build the image, install the units, daemon-reload
scripts/start.sh      # systemctl --user start the pod, print the URL
scripts/stop.sh       # systemctl --user stop the pod
scripts/restart.sh    # stop, then start
scripts/build.sh      # rebuild the image only
scripts/uninstall.sh  # stop and remove container, pod, image, unused base image
scripts/uninstall.sh --purge --remove-quadlets  # also volumes (build leftovers) and the installed units
```

| Script | Does |
|--------|------|
| `install.sh` | Checks prerequisites, builds `localhost/course-podman-web:latest`, renders `quadlet/*` into `~/.config/containers/systemd/`, runs `systemctl --user daemon-reload`. |
| `build.sh` | Builds or rebuilds the viewer image. |
| `start.sh` | Starts `course-podman-pod.service` and `course-podman-web.service`, prints the URL. |
| `stop.sh` | Stops both services. |
| `restart.sh` | Runs `stop.sh`, then `start.sh`. |
| `uninstall.sh` | Removes everything the viewer needed; `--purge` also removes volumes, `--remove-quadlets` the installed units. Reports leftovers and exits non-zero if any remain. |
| `build-course-pdf.sh` | Regenerates `dist/course_podman.md` and `.pdf` in containers. |
| `build-slides.sh` | Regenerates `slides/*.odp` in a container. |

Every script supports `-h`/`--help` and works from any directory. Shared names and ports live in `scripts/common.sh`.

A second, separate instance (for example for testing) gets its own names and ports: `JOB=<slug> PORT_OFFSET=<n> scripts/install.sh` (and the same variables for every other script) suffixes every name with `-<slug>` and adds `<n>` to the published port. `JOB=<slug> scripts/uninstall.sh --purge --remove-quadlets` removes only that instance.

[↑ Go to TOC](#table-of-contents)

## Suggested Pacing

See `COURSE_OUTLINE.md` for rough time estimates per module.

[↑ Go to TOC](#table-of-contents)


# License

This project is licensed under the
Creative Commons Attribution-NonCommercial-ShareAlike 4.0 International (CC BY-NC-SA 4.0).

https://creativecommons.org/licenses/by-nc-sa/4.0/

[↑ Go to TOC](#table-of-contents)

© 2026 UncleJS — Licensed under CC BY-NC-SA 4.0
