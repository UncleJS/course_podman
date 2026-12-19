# Module 0: Setup (Fedora/RHEL + systemd)
[![CC BY-NC-SA 4.0](https://img.shields.io/badge/License-CC%20BY--NC--SA%204.0-lightgrey)](../LICENSE.md)
[![RHEL 10](https://img.shields.io/badge/platform-RHEL%2010-red)](https://access.redhat.com/products/red-hat-enterprise-linux)
[![Podman](https://img.shields.io/badge/Podman-rootless-purple)](https://podman.io)

<a id="table-of-contents"></a>

## Table of Contents

- [Learning Goals](#learning-goals)
- [Why Fedora/RHEL and Why Rootless](#why-fedorarhel-and-why-rootless)
- [Install](#install)
- [cgroups v2 Check (Required)](#cgroups-v2-check-required)
- [Rootless Prereqs](#rootless-prereqs)
- [Understanding the User Namespace Setup](#understanding-the-user-namespace-setup)
- [SELinux Quick Check (Fedora/RHEL)](#selinux-quick-check-fedorarhel)
- [First Container](#first-container)
- [Where Things Live (Rootless)](#where-things-live-rootless)
- [Create a Course Workspace](#create-a-course-workspace)
- [Recommended Shell Safety](#recommended-shell-safety)
- [Linger — Boot Safety for User Services](#linger--boot-safety-for-user-services)
- [Version Matrix and Compatibility Notes](#version-matrix-and-compatibility-notes)
- [Checkpoint](#checkpoint)
- [Quick Quiz](#quick-quiz)
- [Further Reading](#further-reading)

This course targets Fedora/RHEL-like systems with systemd, using rootless Podman.


[↑ Back to TOC](#table-of-contents)

## Learning Goals

- Install Podman and verify basic functionality.
- Confirm your system supports rootless containers (subuid/subgid).
- Know where logs and state live for rootless Podman.
- Confirm cgroups v2 is enabled (required by Podman 6).
- Confirm Podman uses SQLite, netavark and pasta (the Podman 6 baseline).
- Set up a lab workspace and a few safety defaults.
- Enable lingering for boot-safe user services.


[↑ Back to TOC](#table-of-contents)

## Why Fedora/RHEL and Why Rootless

This course makes three deliberate choices:

1. **Fedora/RHEL** — because they ship a production-grade Podman, cgroups v2 by default, and SELinux enforcement. The security model is coherent out of the box.

2. **Rootless Podman** — because running containers as an unprivileged user means a container escape does not give the attacker root on the host. It is the right default for servers and developer machines alike.

3. **systemd (Quadlet)** — because systemd is already the init system on RHEL/Fedora. Using it for container lifecycle means you get restart policies, log aggregation, and boot integration for free, without a container daemon running as root.

```mermaid
graph TD
    A["Traditional container model"] --> B["Container daemon<br/>(Docker) running as root"]
    B --> C["All containers managed<br/>by root-owned process"]
    C --> D["Container escape = root on host"]

    E["Podman rootless model"] --> F["No persistent daemon<br/>Each user runs own containers"]
    F --> G["Containers owned by your UID<br/>via user namespace"]
    G --> H["Container escape =<br/>unprivileged host user only"]

    style D fill:#3d0000,color:#ffcccc
    style H fill:#003d00,color:#ccffcc
```


[↑ Back to TOC](#table-of-contents)

## Install

> **One-time admin prerequisite:** installing the Podman package needs `sudo`. Everything after that runs rootless as your own user.

**Fedora:**

```bash
sudo dnf install -y podman  # install Podman package
```

**RHEL 10 (package availability depends on subscription/repos):**

```bash
sudo dnf install -y podman  # install Podman package
```

**Verify the installation:**

```bash
podman --version  # print Podman version
podman info       # print Podman host configuration (storage, runtime, cgroups)
```

**Record your exact versions** — useful for debugging and for searching release notes:

```bash
podman --version                        # Podman version string
rpm -q podman 2>/dev/null || true       # RPM package version
rpm -q crun 2>/dev/null || true         # OCI runtime version
uname -r                                # kernel version
```

This course assumes **Podman 6.1** on RHEL 10.3 or current Fedora, with cgroups v2. Podman 6 needs cgroups v2, the SQLite database, the netavark network backend and pasta for rootless networking. The older options (cgroups v1, BoltDB, CNI, slirp4netns) were removed in 6.0. The version table later in this module is feature history, not the course baseline.

> **Podman 5.x:** Most labs work unchanged on Podman 5.x. Where a command or its output differs, the module shows the Podman 5.x form in a note like this one. [Appendix 95](95-podman-6-changes.md) lists every difference.

**Pre-flight check.** Run this once before you start, and again before you upgrade an existing host to Podman 6:

```bash
podman info --format '{{.Host.DatabaseBackend}} {{.Host.NetworkBackend}} {{.Host.RootlessNetworkCmd}} {{.Host.CgroupsVersion}}'
```

Expected output on Podman 6:

```
sqlite netavark pasta v2
```

> **Podman 5.x:** The same command works. If it prints `boltdb`, `cni`, `slirp4netns` or `v1`, fix that before you upgrade: Podman 6 cannot use any of them. Run `podman system migrate --migrate-db` to move a BoltDB database to SQLite (Podman 6 also migrates it automatically on first start).


[↑ Back to TOC](#table-of-contents)

## cgroups v2 Check (Required)

**Podman 6 requires cgroups v2.** Podman 6.0 removed cgroups v1 support, so Podman does not run at all on a v1 host. Quadlet and rootless resource limits need v2 on older Podman versions too.

> **Changed in Podman 6:** cgroups v1 support is gone. See [Appendix 95](95-podman-6-changes.md).

**Check:**

```bash
podman info --format '{{.Host.CgroupsVersion}}'  # expected: v2
```

Expected output: `v2`

If you see `v1` (only possible on Podman 5.x or older):
- RHEL 8 boots with cgroups v1 by default. RHEL 9, RHEL 10 and Fedora ≥ 31 use v2.
- You can enable v2: add `systemd.unified_cgroup_hierarchy=1` to the kernel command line in GRUB and reboot.
- For this course, upgrading to RHEL 10 or current Fedora is the easier path. Podman 6 will not start on a v1 host.

**Verify at the kernel level:**

```bash
stat -fc %T /sys/fs/cgroup  # should print: cgroup2fs
```


[↑ Back to TOC](#table-of-contents)

## Rootless Prereqs

Rootless Podman uses Linux **user namespaces** to map UIDs inside containers to unprivileged UIDs on the host. This requires `/etc/subuid` and `/etc/subgid` entries for your user.

**Check your subuids/subgids:**

```bash
grep "^$USER:" /etc/subuid /etc/subgid  # show subuid and subgid entries for current user
```

Expected output (example):

```
/etc/subuid:myuser:100000:65536
/etc/subgid:myuser:100000:65536
```

If those are missing, create them (one-time admin prerequisite, uses `sudo`; coordinate the range with your admin policy):

```bash
sudo usermod --add-subuids 100000-165535 --add-subgids 100000-165535 "$USER"  # grant subuid/subgid range
```

**Log out and back in** after updating subuids/subgids so the systemd user session picks up the new ranges. `newuidmap` reads `/etc/subuid` when a user namespace is created. If Podman storage was already initialized before those entries existed, also run:

```bash
podman system migrate  # rebuild storage mappings after a late subuid change
```

Verify the mapping is active:

```bash
podman unshare cat /proc/self/uid_map  # show UID mapping inside user namespace
```

A typical rootless map looks like this (your UID and subuid start will differ):

```
         0       1000          1
         1     100000      65536
```

Line 1: container UID 0 is your own UID. Line 2: container UID 1 and up come from `/etc/subuid`. Compare this to the diagram in the next section.


[↑ Back to TOC](#table-of-contents)

## Understanding the User Namespace Setup

When you run `podman run` as a non-root user:

```mermaid
graph LR
    subgraph "Inside container"
        C0["root (uid 0)"]
        C1["uid 1"]
        C2["app user (uid 1001)"]
    end
    subgraph "Host kernel view"
        H0["your UID (e.g. 1000)"]
        H1["subuid start (e.g. 100000)"]
        H2["subuid start + 1000 (e.g. 101000)"]
    end
    C0 -->|"mapped to"| H0
    C1 -->|"mapped to"| H1
    C2 -->|"mapped to"| H2
```

The container's `root (uid 0)` is mapped to **your** UID, not to the first subuid. Container UID 1 maps to the start of `/etc/subuid` (100000 in the example). Container UID 1001 maps to `subuid_start + 1000` (101000), because container UID 0 used the single slot for your own UID. This means:

- The container process has "root" privileges inside its namespace.
- On the host, that process runs as your unprivileged UID.
- Processes that are not UID 0 inside the container run as subordinate UIDs from `/etc/subuid`.
- Even if the container escapes, the attacker is still an unprivileged host user — not real root.

This is why `/etc/subuid` and `/etc/subgid` are security-critical configuration, not just administrative overhead.


[↑ Back to TOC](#table-of-contents)

## SELinux Quick Check (Fedora/RHEL)

SELinux is usually enforcing on RHEL/Fedora. You do not need to understand the full policy model now, but you should be able to recognize when it affects your containers.

**Check SELinux mode:**

```bash
getenforce  # print SELinux mode: Enforcing, Permissive, or Disabled
```

**What this means for containers:**

| Mode | Effect on containers |
|---|---|
| Enforcing | SELinux labels are checked. Bind mounts need `:Z` or `:z`. |
| Permissive | SELinux denials are logged but not enforced. Containers work but you miss real denials. |
| Disabled | No SELinux. Not recommended in production. |

**Golden rules for this course:**

- Prefer **named volumes** over bind mounts — volumes are automatically labelled correctly.
- If you must use a bind mount, always add `:Z` (private) or `:z` (shared).
- Never disable SELinux to fix a container issue.

If you see `permission denied` errors that seem wrong, check for SELinux denials (reading the audit log is a one-time admin step and needs `sudo`):

```bash
sudo ausearch -m avc -ts recent 2>/dev/null || sudo journalctl -b -t audit -g denied  # audit log is not readable rootless
```

An empty result means no recent AVC denials (or the audit daemon is not recording them). A rootless user cannot read the audit log, so `ausearch` without `sudo` fails even when denials exist.


[↑ Back to TOC](#table-of-contents)

## First Container

Run a simple container to verify everything is working:

```bash
podman run --rm docker.io/library/alpine:latest uname -a  # run container, print kernel info
```

If this works, you have:

- Network access to pull images from Docker Hub.
- A working storage backend (`overlay` or `vfs`).
- A working OCI runtime (`crun` on RHEL/Fedora).
- A working user namespace setup.

**Verify the storage driver in use:**

```bash
podman info --format '{{.Store.GraphDriverName}}'  # should print: overlay
```

`overlay` is the preferred driver. `vfs` works but is slower and uses more disk space.

**Verify the OCI runtime:**

```bash
podman info --format '{{.Host.OCIRuntime.Name}}'  # should print: crun
```


[↑ Back to TOC](#table-of-contents)

## Where Things Live (Rootless)

Understanding the directory layout helps you debug storage problems and know what to back up.

| Purpose | Path |
|---|---|
| Container image storage | `~/.local/share/containers/storage/` |
| Container runtime files | `/run/user/<uid>/containers/` |
| Quadlet unit files | `~/.config/containers/systemd/` |
| Podman secrets store | `~/.local/share/containers/storage/secrets/` |
| Podman config (your overrides) | `~/.config/containers/` (prefer drop-ins in `containers.conf.d/`) |
| Podman default config (vendor) | `/usr/share/containers/` (Podman 6, RHEL 10.3) |
| Registry auth (default) | `${XDG_RUNTIME_DIR}/containers/auth.json` |

The default auth file lives under `/run` and **does not survive reboot**. For a login that should persist, pass an explicit file:

```bash
podman login --authfile "$HOME/.config/containers/auth.json" docker.io  # persist credentials across reboot
```

**Logs:**

```bash
podman logs <name>                           # container stdout/stderr logs
journalctl --user -u <service>.service       # Quadlet/systemd-managed container logs
journalctl --user -b -n 100 --no-pager       # all user-session log entries this boot
```

**Check disk usage for container storage:**

```bash
podman system df  # show disk usage: images, containers, volumes
```


[↑ Back to TOC](#table-of-contents)

## Create a Course Workspace

Pick a stable working directory for lab files:

```bash
mkdir -p ~/podman-labs  # create lab workspace
```

Set up a simple alias for the course repo (if cloned locally):

```bash
# Optional: keep a reference to your course repo
COURSE_REPO=~/course_podman   # path to the course git repo
```

You'll run most labs from this directory. Keep it tidy — label or prefix experiment containers so you can clean them up easily.


[↑ Back to TOC](#table-of-contents)

## Recommended Shell Safety

These reduce accidents in lab environments:

```bash
set -o noclobber   # prevent overwriting existing files with > redirect
```

Use `set -euo pipefail` in lab scripts:

```bash
#!/usr/bin/env bash
set -euo pipefail  # exit on error, unset variable, or pipe failure
```

- `-e`: exit immediately on error (prevents silently continuing after a failure).
- `-u`: treat unset variables as errors.
- `-o pipefail`: catch failures inside pipelines (e.g., `cmd1 | cmd2`).

Do not apply `set -e` interactively — it can cause confusing session exits.


[↑ Back to TOC](#table-of-contents)

## Linger — Boot Safety for User Services

Systemd user sessions normally only run while a user is logged in. For a server that should run containers at boot (before login), enable **lingering** (one-time admin prerequisite, needs `sudo`):

```bash
sudo loginctl enable-linger "$USER"  # allow user services to start at boot, without login
```

**Verify linger is enabled:**

```bash
loginctl show-user "$USER" | grep Linger  # expected: Linger=yes
```

Without linger: your Quadlet services start only when you SSH in.
With linger: your Quadlet services start at boot, before any login.

This is a one-time setup per user on each machine.


[↑ Back to TOC](#table-of-contents)

## Version Matrix and Compatibility Notes

Different RHEL/Fedora versions shipped these features at different Podman releases. This table is **history**. This course assumes Podman 6.1, where all of them are present, pasta is the only rootless network helper, and netavark is the only network backend:

| Feature | Minimum Podman version |
|---|---|
| Quadlet (`.container` units) | 4.4 |
| `podman secret` | 3.1 |
| `podman play kube` (renamed `podman kube play` in 4.3; the old name still works) | 3.0 |
| `podman auto-update` | 3.2 |
| `podman pod` | 1.0 |
| Build secrets (`--secret`) | 3.0 (via Buildah) |
| Health checks in Quadlet | 4.5 |
| pasta as the default rootless network helper | 5.0 |
| `podman quadlet install/list/print/rm` | 5.6 |
| Quadlet `.artifact` units | 5.7 |
| cgroups v2, SQLite, netavark and pasta required (v1, BoltDB, CNI, slirp4netns removed); bridge networks isolated by default; config read from `/usr/share/containers` plus drop-ins | 6.0 |
| `podman volume rename`, `podman network rm --ignore`, Quadlet `ImageVolume=` | 6.1 |

Check your version:

```bash
podman --version  # print Podman version
```

If a lab step fails unexpectedly, check whether your version supports the feature before debugging further.


[↑ Back to TOC](#table-of-contents)

## Checkpoint

- `podman info` runs without errors.
- `podman run --rm docker.io/library/alpine:latest uname -a` works rootless.
- `podman info --format '{{.Host.CgroupsVersion}}'` prints `v2`.
- The pre-flight check prints `sqlite netavark pasta v2`.
- `/etc/subuid` and `/etc/subgid` have entries for your user.
- `podman unshare cat /proc/self/uid_map` shows container UID 0 mapped to your UID.
- `getenforce` prints `Enforcing` or `Permissive` (not Disabled).
- You know where container images are stored (`~/.local/share/containers/storage/`).
- `loginctl show-user "$USER"` shows `Linger=yes` if this machine should start Quadlet services at boot.


[↑ Back to TOC](#table-of-contents)

## Quick Quiz

1) What does `podman unshare` do, and when would you use it?

2) You run `podman run --rm alpine echo hello` and get `permission denied` on a bind-mounted directory. What is the first thing to check on an RHEL system?

3) What two things must be true for Quadlet services to start at boot without a login?

4) Why does Podman 6 refuse to run on a cgroups v1 host? What did cgroups v1 already break on Podman 5 (resource limits, rootless delegation)?

5) Your colleague says "I disabled SELinux so my containers work". What security risk did they introduce?


[↑ Back to TOC](#table-of-contents)

## Further Reading

- Podman install docs: https://podman.io/docs/installation
- Podman release notes (6.0 and 6.1 breaking changes): https://github.com/containers/podman/blob/main/RELEASE_NOTES.md
- What changed in Podman 6 for this course: [Appendix 95](95-podman-6-changes.md)
- Rootless Podman tutorial: https://github.com/containers/podman/blob/main/docs/tutorials/rootless_tutorial.md
- cgroups v2 (kernel docs): https://www.kernel.org/doc/html/latest/admin-guide/cgroup-v2.html
- `loginctl` (linger for user services): https://www.freedesktop.org/software/systemd/man/latest/loginctl.html
- SELinux with containers (RHEL docs): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/9/html/using_selinux/assembly_using-selinux-with-containers_using-selinux
- `subuid(5)` man page: https://man7.org/linux/man-pages/man5/subuid.5.html


[↑ Back to TOC](#table-of-contents)

---

© 2026 UncleJS — Licensed under [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/)
