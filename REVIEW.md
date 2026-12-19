# Project Review
[![CC BY-NC-SA 4.0](https://img.shields.io/badge/License-CC%20BY--NC--SA%204.0-lightgrey)](LICENSE.md)
[![RHEL 10](https://img.shields.io/badge/platform-RHEL%2010-red)](https://access.redhat.com/products/red-hat-enterprise-linux)
[![Podman 6.x](https://img.shields.io/badge/Podman-6.x-purple)](https://podman.io)

<a id="table-of-contents"></a>

## Table of Contents

- [Podman 6.1.4 Review — 2026-12-19](#podman-614-review--2026-12-19)
  - [Not verified in this pass](#not-verified-in-this-pass)
- [History: Review 2026-10-03 (Podman 5.8.7)](#history-review-2026-10-03-podman-587)
- [History: Verified in That Pass](#history-verified-in-that-pass)
- [History: Residual Pass](#history-residual-pass)
- [History: Follow-through](#history-follow-through)
- [History: Command Mismatches](#history-command-mismatches)
- [History: Left as Written](#history-left-as-written)

The newest review comes first. Older reviews are kept below as history; their findings refer to the Podman version checked at the time.

[↑ Back to TOC](#table-of-contents)

## Podman 6.1.4 Review — 2026-12-19

A deep pass over every module, example, cheatsheet, exam, script and the slide source, checked against Podman 6.1.4 (netavark and aardvark-dns 2.1.0, pasta, SQLite, cgroups v2) on RHEL 10.3. Commands were run on the host with rootless Podman, and Quadlet units were checked with the generator's dry run. The course now targets Podman 6.1, with `Podman 5.x:` fallback notes and `Changed in Podman 6:` callouts in the modules, and a new reference appendix, [Module 95](modules/95-podman-6-changes.md), that compares Podman 6 with Podman 4.x/5.x and gives an upgrade checklist.

| # | Severity | Area | Finding | Status |
|---|----------|------|---------|--------|
| 22 | High | Modules 00, 01, 06, slides, cheatsheets | Podman 6 removed slirp4netns, CNI, iptables, cgroups v1 and BoltDB. The course still offered `--network slirp4netns`, `Slirp4NetnsOptions`, `--network-cmd-path` and CNI as options, and treated cgroups v1 as supported | Resolved. pasta, netavark, nftables, cgroups v2 and SQLite are the only paths taught; the old ones appear only as history or in `Podman 5.x:` notes |
| 23 | High | Module 03 | `registries.conf` was looked up only in `/etc/containers/`. Podman 6 ships the defaults in `/usr/share/containers/` with drop-ins, reads only one main file, and accepts only v2 syntax | Resolved. The module reads `/usr/share/containers/` first and uses drop-ins in `~/.config/containers/registries.conf.d/` |
| 24 | High | Module 05 | `podman volume prune` keeps named volumes in Podman 6, so the cleanup step left the lab volumes behind | Resolved. Cleanup uses `podman volume prune --all` |
| 25 | Medium | Module 06 | User-defined bridge networks are isolated by default in Podman 6 (`isolate=strict`), so cross-network steps no longer behaved as described | Resolved. The module explains strict isolation and `--opt isolate=false` |
| 26 | Medium | Modules 01, 06 | The rootless default network was described as a bridge. A rootless container on the default network uses pasta | Resolved |
| 27 | Medium | Module 07 | The pod infra container name and the pod lifecycle commands did not match what Podman prints | Resolved |
| 28 | Medium | Module 06 | The network alias step on `podman network connect` did not work as written | Resolved |
| 29 | Medium | Modules 02, 04 | `podman secret rm -f` and a `sleep 1` placed after the command it should wait for made two steps fail | Resolved |
| 30 | Medium | Module 12 | The nginx hardening lab dropped capabilities and ownership nginx needs, and the fork-bomb demo needed tighter limits | Resolved |
| 31 | Medium | Modules 10, 13 | The port-conflict drill did not retry after freeing the port, and Module 10 cleanup missed resources it created | Resolved |
| 32 | Medium | Module 11, examples | `podman quadlet print`, the list of unit types and `Notify=healthy` did not match Podman 6, and the per-type man pages were not mentioned | Resolved |
| 33 | Medium | Capstone | Healthcheck, backup dump permissions and root password rotation steps failed when followed in order; images were not pinned | Resolved |
| 34 | Low | Scripts | `build-course-pdf.sh` and `build-slides.sh` had no SPDX header and no `-h`, used unpinned images and did not source `scripts/common.sh`. `uninstall.sh` left build staging volumes and containers behind and its leftover check did not use the repo label | Resolved. Images pinned in `scripts/common.sh` (`python:3.13-alpine`, `pandoc/latex:3.14`, `nginx-unprivileged:1.30-alpine`, `odfpy==1.4.1`); staging resources carry the repo label; `uninstall.sh` checks leftovers by label and name. shellcheck reports no findings |
| 35 | Low | Docs | Some sections had no back link, the README badges were not directly under the title, and some files lacked the license footer | Resolved |
| 36 | Medium | Modules 80, 11 | Several Quadlet files were passed to one `podman quadlet install`; the man page documents one Quadlet file (plus non-Quadlet extras), a directory, or a `.quadlets` file | Resolved. The capstone stages its units in a temporary directory and installs that with `--application capstone`; Module 11 installs one file per command |
| 37 | Medium | Module 08 | The text said `system prune --volumes` follows the anonymous-only rule and suggested `--all`, which on `system prune` removes all unused images | Resolved |
| 38 | Low | Capstone unit | `cap-mariadb.container` had `Notify=healthy` with a 900 s start timeout and no `HealthOnFailure=` | Resolved. `HealthOnFailure=kill` added (also in the Module 11 snippet) |
| 39 | Low | Module 03, 95, 08, slides | The "first file wins" check listed files in name order; build-cache pruning was attributed to `system prune --build`; `secret rm -i` was labelled as new in 6.1 (it is a 4.x option); a CVE had no link | Resolved |
| 40 | Low | Scripts | `uninstall.sh` called `podman volume rm --ignore`, which does not exist, and did not remove images pulled by earlier, unpinned versions of the scripts | Resolved. Uses `volume rm -f`; `LEGACY_IMAGES` in `scripts/common.sh` is removed and checked too |

### Not verified in this pass

The systemd user manager on the review host refused D-Bus connections for most of the pass, so these were checked only with the Quadlet generator's dry run and the man pages, not run for real:

- `podman quadlet install`, `list`, `print` and `rm` (including the directory install in the capstone).
- Starting `.container`, `.kube`, `.network` and `.volume` units with `systemctl --user`, and `Notify=healthy` / `HealthOnFailure=kill` behaviour under systemd.
- Containers on user-defined bridge networks once aardvark-dns could no longer start (the isolation results in Module 06 were checked earlier in the pass, before the outage).

The regenerated `dist/` and `slides/` follow from these source changes; rebuild them with `scripts/build-course-pdf.sh` and `scripts/build-slides.sh`.

[↑ Back to TOC](#table-of-contents)

## History: Review 2026-10-03 (Podman 5.8.7)

A pass over every module, example, cheatsheet, exam, and the slide source, checked against Podman 5.8.7 and `podman-systemd.unit(5)` on this host. The teaching sequences that were already right were left in place. The defects below were fixed in this revision.

| # | Severity | Area | Finding | Status |
|---|----------|------|---------|--------|
| 1 | High | Modules 00, 01, 12 | Container UID 0 was drawn as the first subuid. It maps to the logged-in UID; subordinate UIDs start at container UID 1 | Resolved |
| 2 | High | Modules 11, 12 | `CapDrop=` / `CapAdd=` are rejected by the Quadlet generator. The keys are `DropCapability=` and `AddCapability=` | Resolved |
| 3 | High | Module 11 | `Restart=unless-stopped` is not a systemd value and the unit fails to load | Resolved |
| 4 | High | Module 06 | `{{.Host.NetworkBackend}}` reports netavark or cni. Pasta vs slirp4netns is `{{.Host.RootlessNetworkCmd}}`, and Podman 5 defaults to pasta | Resolved |
| 5 | High | Capstone units | `capnet` was not internal, Adminer was published on all interfaces, and the backup filename used `${ts}`, which systemd expands to empty | Resolved |
| 6 | High | Module 14 | Rollback was described as a late healthcheck. It follows a failed systemd start, which needs `Notify=healthy` | Resolved |
| 7 | Medium | Modules 02, 03, 04, 05, 08, 10, 13, 90 | Labs and commands that do not do what the text claimed (missing `podman debug`, invalid `registries.conf`, SELinux type, play kube kinds, SOPS recipe, and others) | Resolved |
| 8 | Medium | Modules 06, 08, 13 | Numbered headings used two spaces, so TOC anchors did not match the heading slug | Resolved |
| 9 | Medium | Assessments, cheatsheets, glossary | Exams had no point scale. Security and troubleshooting sheets did not match their README descriptions. Glossary still called pasta optional | Resolved |
| 10 | Low | Slides | A handful of bullets disagreed with the labs (lab path, backend field, 11a service name, capstone backup) | Resolved in `scripts/build_slides.py`; decks regenerated with this revision |

[↑ Back to TOC](#table-of-contents)

## History: Verified in That Pass

- Quadlet `--dryrun` on this host: `capnet` is created with `--internal`, Adminer publishes `127.0.0.1:10122:8080`, auto-update uses `--sdnotify=healthy`, and the backup `ExecStart` keeps `$$` and `%%` so systemd expands them when the job starts. No `CapDrop=` and no empty `all-.sql`.
- `podman info` on this host reports `NetworkBackend=netavark` and `RootlessNetworkCmd=pasta`. Learner docs point at `RootlessNetworkCmd`.
- Modules 06, 08, and 13 use a single space in numbered headings so the GitHub-style TOC fragments match.
- `dist/course_podman.md` and `dist/course_podman.pdf` were regenerated on 2026-10-03.

[↑ Back to TOC](#table-of-contents)

## History: Residual Pass

The Podman 5 and Quadlet fixes above were left in place. This pass closed what that review still had open.

| # | Severity | Area | Finding | Status |
|---|----------|------|---------|--------|
| 11 | Medium | Combined PDF | In-document links missed their targets: em-dash slugs, headings whose ids start with a digit, and repeated titles such as Learning Goals | Resolved in the assembler only. Each source file gets a letter-prefixed heading id, and that file's `](#slug)` links are rewritten to it. Module files are unchanged. The pandoc log from this rebuild reports no undefined references |
| 12 | Medium | Module 9 | The stack lab still created a secret with a literal `printf` password, which lands in shell history | Resolved. The create step uses `read -rs` and `printf '%s' "$p"`, then `unset` |
| 13 | Low | Rootless cheat sheet | The sheet did not mention the UID map, pasta, or the auth file that disappears on reboot | Resolved |
| 14 | Low | Exam A | The rubric scored a container that exits, and the exam never provided one | Resolved. `examples/exams/exam-a.sh` starts it. The prompt does not say why it exits |

`dist/` and `slides/` were regenerated after the Module 9 edit.

[↑ Back to TOC](#table-of-contents)

## History: Follow-through

Labs that failed when followed in order, and slides that disagreed with those labs.

| # | Severity | Area | Finding | Status |
|---|----------|------|---------|--------|
| 15 | Medium | Module 6 | Later port demos reused host port 8080 while `web1` was still up, section 6.2 disconnected a container section 6.1 had already removed, and the section 8 TOC slug dropped a hyphen | Resolved |
| 16 | Medium | Module 7 | The log sidecar mounts nginx's log directory. That image symlinks an empty dir to stdout, so the sidecar never sees an access log | Resolved. Symlinks are replaced with files. `:Z` is omitted on the named volume |
| 17 | Medium | Modules 11, 11a, 14, 80 | nginx verify used `wget` inside an image that has none. Rotation deleted a secret the lab never created. The auto-update intro still described a late healthcheck and `AutoUpdatePolicy=`. The capstone runbook used system `systemctl` and queried MariaDB before it was ready | Resolved |
| 18 | Low | Exams, slides, cheat sheets | Exam A scored a no-container failure its fixture does not create. Exam B said the stack was given. Several slide bullets and three cheat-sheet gaps disagreed with the modules | Resolved |

`dist/` and `slides/` were regenerated after this pass.

[↑ Back to TOC](#table-of-contents)

## History: Command Mismatches

A few verify commands still called tools the image does not ship, and a few slide bullets still used short names.

| # | Severity | Area | Finding | Status |
|---|----------|------|---------|--------|
| 19 | Medium | Module 9 | Steps 8 and 9 ran `nc` and `wget` inside Adminer. That PHP image has neither, so the check never printed "DB reachable" | Resolved. Alpine on `stacknet` uses `nc -w 1`. The host uses `curl` on port 10126 |
| 20 | Low | Modules 6, 13 | Section 13.2 and the Module 13 sidecar note still used `nc -zv`, and 13.2 still called `ss` inside images that do not have it. `myapp-net` and `db-internal` were never removed | Resolved |
| 21 | Low | Slides, Module 02 | Lifecycle, Lab 04, Lab 07, and the fully-qualified-name slide still told learners to type short image names | Resolved |

`dist/` and `slides/` were regenerated after this pass.

[↑ Back to TOC](#table-of-contents)

## History: Left as Written

The tags-vs-digests lesson, the secret threat model, the Quadlet generator explanation, and the Module 13 debug loop were already accurate. They were not rewritten. Module 9's secret create was left as it was; only the Adminer verify commands changed. `examples/stack/stack.sh` only changed its non-interactive hint, which now uses `read -rs`.

[↑ Back to TOC](#table-of-contents)

---

© 2026 UncleJS — Licensed under [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/)
