# Agent instructions — course_podman
[![CC BY-NC-SA 4.0](https://img.shields.io/badge/License-CC%20BY--NC--SA%204.0-lightgrey)](LICENSE.md)
[![RHEL 10](https://img.shields.io/badge/platform-RHEL%2010-red)](https://access.redhat.com/products/red-hat-enterprise-linux)
[![Podman 6.x](https://img.shields.io/badge/Podman-6.x-purple)](https://podman.io)

This repository is a self-paced Podman training course (Markdown modules + generated slides/PDF). There is no application code; "building" means regenerating course artifacts.

## Layout

| Path | Purpose |
|------|---------|
| `modules/` | Course content, one Markdown file per module (source of truth) |
| `cheatsheets/` | Quick references (CLI, Quadlet, rootless, security, troubleshooting) |
| `examples/` | Lab files referenced by modules: Containerfiles, Quadlet units, kube YAML, systemd units, stack script |
| `slides/` | Generated ODP decks — do not hand-edit; regenerate via `scripts/build-slides.sh` |
| `dist/` | Generated combined course (`course_podman.md` + `.pdf`) — do not hand-edit; regenerate via `scripts/build-course-pdf.sh` |
| `scripts/` | Build tooling and the course-viewer lifecycle scripts (containerized; nothing runs on the host except `podman`, `systemctl --user` and POSIX shell) |
| `quadlet/`, `Containerfile`, `site/` | Course viewer pod (nginx, `127.0.0.1:10129`), installed by `scripts/install.sh` |
| `MODULES.md` | Canonical ordered module list — the PDF build parses this file |

## Ports

- Host ports come from the registered range 10120-10129 only (`COURSE_PORT_RANGE` in `scripts/common.sh`). Labs use 10120-10128, the course viewer 10129. The README "Ports" table is the map; keep it updated when a lab changes a port.
- Change only the host side of a mapping; ports inside containers stay as they are. Never publish a database port.

## Module numbering

- `00`–`14`: core sequence, in order.
- `11a`: add-on to Module 11 (Quadlet + secrets).
- `80`: capstone project. `90`: optional elective/survey. `95`: appendix, Podman 6 vs older versions (reference, no lab). The gaps are intentional.

## Builds

- PDF: `scripts/build-course-pdf.sh` — stages the repo into a Podman named volume, assembles `dist/course_podman.md` with containerized Python, renders the PDF with the `pandoc/latex` container.
- Slides: `scripts/build-slides.sh` — runs `scripts/build_slides.py` in a Python container (installs `odfpy==1.4.1` inside the container) and extracts the `.odp` files.
- Build and base images are pinned to a major.minor tag in `scripts/common.sh` (`PYTHON_IMAGE`, `PANDOC_IMAGE`, `ODFPY_VERSION`, `BASE_IMAGE`); keep `ARG BASE_IMAGE` in the `Containerfile` in step. Staging containers and volumes carry `REPO_LABEL` so `scripts/uninstall.sh` can find them.
- No bind mounts; named volumes only. No Python/pip on the host.
- After editing any module, rebuild both `dist/` and `slides/` and commit the regenerated artifacts.

## Conventions to preserve

- Every module starts with the title, the CC BY-NC-SA 4.0 + RHEL 10 + Podman badges, then `<a id="table-of-contents"></a>` and a Table of Contents; sections end with `[↑ Back to TOC](#table-of-contents)`.
- Every Markdown file ends with a `---` rule and the footer `© 2026 UncleJS — Licensed under [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/)`. Keep the license consistent everywhere (including `dist/`).
- Mermaid diagrams: quote labels containing special characters, use `<br/>` (not literal `\n`) for line breaks.
- A new module must be added to `MODULES.md` (PDF build input), `COURSE_OUTLINE.md`, and the `SLIDES` list in `scripts/build_slides.py`.
- Target platform is RHEL 10 with rootless Podman 6.1 + systemd/Quadlet; keep commands, output and paths consistent with that (checked against 6.1.4).
- Podman 6 is primary, Podman 5.x a fallback. Where 5.x differs, add a blockquote starting `> **Podman 5.x:**` with the old command, output or path. Mark behaviour that is new in Podman 6 with `> **Changed in Podman 6:**` and the release. Every such change must also be in the comparison tables of `modules/95-podman-6-changes.md` (and its "Where the course covers each change" table).
- Do not teach removed features (slirp4netns, CNI, iptables, cgroups v1, BoltDB) except as history or in a `Podman 5.x:` note.
- Timestamps/dates in content use `yyyy-MM-dd`.

---

© 2026 UncleJS — Licensed under [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/)
