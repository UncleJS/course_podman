# Appendix (Module 95): Podman 6 — What Changed
[![CC BY-NC-SA 4.0](https://img.shields.io/badge/License-CC%20BY--NC--SA%204.0-lightgrey)](../LICENSE.md)
[![RHEL 10](https://img.shields.io/badge/platform-RHEL%2010-red)](https://access.redhat.com/products/red-hat-enterprise-linux)
[![Podman](https://img.shields.io/badge/Podman-rootless-purple)](https://podman.io)

<a id="table-of-contents"></a>

## Table of Contents

- [Who This Appendix Is For](#who-this-appendix-is-for)
- [How the Course Marks Version Differences](#how-the-course-marks-version-differences)
- [Version Timeline](#version-timeline)
- [What Changed: Podman 4.x/5.x vs Podman 6.x](#what-changed-podman-4x5x-vs-podman-6x)
  - [Platform](#platform)
  - [Database](#database)
  - [Networking](#networking)
  - [Configuration Files](#configuration-files)
  - [Storage and Volumes](#storage-and-volumes)
  - [Quadlet](#quadlet)
  - [CLI Behaviour](#cli-behaviour)
  - [Unchanged but Often Asked](#unchanged-but-often-asked)
  - [podman machine (Brief)](#podman-machine-brief)
- [Pre-upgrade and Post-upgrade Checklist](#pre-upgrade-and-post-upgrade-checklist)
  - [Before You Upgrade (on Podman 5.x)](#before-you-upgrade-on-podman-5x)
  - [After You Upgrade (on Podman 6.x)](#after-you-upgrade-on-podman-6x)
- [Where the Course Covers Each Change](#where-the-course-covers-each-change)
- [Checkpoint](#checkpoint)
- [Sources](#sources)

This appendix is a reference, not a lab. Read it once after Module 00, and come back to it whenever a command, an output or a config path in the course does not match what you see.

[↑ Back to TOC](#table-of-contents)

## Who This Appendix Is For

- **Learners coming from Podman 4.x or 5.x.** You already know Podman, and you want the list of what Podman 6 removed, renamed or changed, and why your old notes or scripts may break.
- **Learners still on Podman 5.x.** The course targets Podman 6.1 (what RHEL 10.3 ships). If your system still runs 5.x, follow the `Podman 5.x:` notes in the modules, and use this appendix to see what will change when you upgrade.
- **Instructors and admins** planning the move of a host from 5.x to 6.x. The [checklist](#pre-upgrade-and-post-upgrade-checklist) is written for you.

Podman 6.0 was released on 2026-06-24 and 6.1 on 2026-08-12. The course was last checked against Podman 6.1.4 on RHEL 10.3. Most of Podman 6 removes backends that Podman 5 had already deprecated. A host that kept the Podman 5 defaults (SQLite, netavark, pasta, cgroups v2) upgrades with few surprises. The surprises that remain are config-file loading, network isolation and `podman volume prune`.

[↑ Back to TOC](#table-of-contents)

## How the Course Marks Version Differences

The modules use two kinds of callout:

> **Changed in Podman 6:** what is new or different in Podman 6, with the release it arrived in.

> **Podman 5.x:** the command, output or path to use instead if you are still on Podman 5.x.

Everything outside these callouts assumes Podman 6.1. Check your version first:

```bash
podman --version  # e.g. "podman version 6.1.4"
```

[↑ Back to TOC](#table-of-contents)

## Version Timeline

The releases that matter for this course. Years are approximate for the 4.x/5.x releases; the 6.x dates are the GitHub release dates.

```mermaid
timeline
    title Podman milestones used in this course
    2023 : 4.4 - Quadlet systemd generator
    2024 : 5.0 - pasta is the rootless default, cgroups v1 deprecated, new BoltDB databases refused, Quadlet .pod units
    2025 : 5.6 - podman quadlet install, list, print, rm
         : 5.7 - Quadlet .artifact units
    2026 : 5.8 - .quadlets multi-unit files, podman system migrate --migrate-db
         : 6.0 on 2026-06-24 - cgroups v1, BoltDB, CNI, iptables and slirp4netns removed
         : 6.1 on 2026-08-12 - volume rename, network rm --ignore, Quadlet ImageVolume=
```

[↑ Back to TOC](#table-of-contents)

## What Changed: Podman 4.x/5.x vs Podman 6.x

Each table lists the area, the old and the new behaviour, what it means for the labs in this course, and the release that brought the change. "Since" is the release where the Podman 6 behaviour first appeared.

### Platform

| Area | Podman 4.x/5.x | Podman 6.x | What it means in this course | Since |
|---|---|---|---|---|
| cgroups | v1 and v2 supported; 5.0 warns on v1 (`PODMAN_IGNORE_CGROUPSV1_WARNING` hides the warning) | **cgroups v2 only.** Podman does not run on a cgroups v1 host | Module 00 makes `podman info --format '{{.Host.CgroupsVersion}}'` = `v2` a hard requirement | 6.0 |
| Compatible Docker API | Older Docker API level | Docker API **v1.44** (6.1 starts work on v1.45) | Only matters if you point Docker clients at `podman system service`; the course does not | 6.0 |
| Project home | `github.com/containers/podman`, Go module `.../podman/v5` | Moved to the CNCF-owned `podman-container-tools` GitHub organisation; Go module `go.podman.io/podman/v6` | Release notes and issue links now point at `github.com/podman-container-tools/podman` | 6.0 |
| Host platforms for `podman machine` | Intel Macs and Windows 10 supported | Intel Macs and Windows 10 no longer supported | None on RHEL; see [podman machine](#podman-machine-brief) | 6.0 |

[↑ Back to TOC](#table-of-contents)

### Database

| Area | Podman 4.x/5.x | Podman 6.x | What it means in this course | Since |
|---|---|---|---|---|
| State database | BoltDB (older installs) or SQLite. 5.0 refuses to create new BoltDB databases; 5.8 migrates BoltDB to SQLite at reboot and adds `podman system migrate --migrate-db` | **SQLite only.** BoltDB support is removed; Podman 6 tries an automatic migration when it finds a BoltDB database | `podman info --format '{{.Host.DatabaseBackend}}'` must print `sqlite`. Migrate on 5.8 before upgrading (see the [checklist](#before-you-upgrade-on-podman-5x)) | 6.0 |

[↑ Back to TOC](#table-of-contents)

### Networking

| Area | Podman 4.x/5.x | Podman 6.x | What it means in this course | Since |
|---|---|---|---|---|
| Network backend | netavark (default since 4.0) or CNI; CNI build-tag gated from 4.8 and off by default in 5.0 | **netavark only** (netavark and aardvark-dns 2.x). CNI removed | `{{.Host.NetworkBackend}}` is always `netavark`. Module 06 no longer mentions CNI except as history | 6.0 |
| Firewall | iptables or nftables | **nftables only.** `firewall_driver` in `containers.conf` accepts `nftables`, `none` or `firewalld` (experimental); empty means netavark picks | Inspect rootless rules with `podman unshare --rootless-netns nft list ruleset`, not `iptables -L` | 6.0 |
| Rootless network command | slirp4netns (default up to 4.x) or pasta (default since 5.0) | **pasta only.** slirp4netns, the global `--network-cmd-path` option and the slirp4netns fields in `podman info` are removed. `--network slirp4netns` fails with "slirp4netns support has been removed" | `{{.Host.RootlessNetworkCmd}}` is `pasta`. Templates using `{{.Host.Slirp4NetNS}}` now fail; old containers created with slirp4netns need `podman system migrate` | 6.0 |
| Bridge network isolation | Networks can reach each other; `isolate=true` opt-in (default only for networks made through the Docker API) | Bridge networks default to **`isolate=strict`**: no traffic to or from other bridge networks. `--opt isolate=false` restores the old behaviour, but only when **both** networks are created with it (checked on 6.1.4: setting it on the client's network alone changes nothing). `podman network inspect` does not show `isolate` on a default network. Netavark 2.1 still lets an isolated network reach ports published on the host | Containers on the *same* network are unaffected. A lab or app that talks across two user-defined networks now needs `--opt isolate=false` (Module 06) | 6.0 |
| Rootless port forwarding | rootlessport | New `containers.conf` key `rootless_port_forwarder`; default `rootlessport`. `pasta` (the "Pesto" forwarder) is experimental and keeps the client's source IP | Shown in `{{.Host.RootlessPortForwarder}}`. The course keeps the default | 6.0 |
| `host.containers.internal` with `--network host` | A public IP of the host | `127.0.0.1` | Only affects containers that use `--network host` | 6.0 |
| Default host IP for `-p` | Always all interfaces unless you pass an IP | Still all interfaces by default; new `containers.conf` key `default_host_ips` changes it | The course still writes `127.0.0.1:` explicitly where a port must stay local | 6.0 |
| Multiple networks | Order of networks not guaranteed | Networks are set up in the order given on the command line; multiple static IPs per network (`--net mynet:ip=...,ip=...`) | No lab depends on this | 6.0 |

[↑ Back to TOC](#table-of-contents)

### Configuration Files

| Area | Podman 4.x/5.x | Podman 6.x | What it means in this course | Since |
|---|---|---|---|---|
| Where the defaults live | Distro defaults mostly in `/etc/containers/` | Distro defaults in **`/usr/share/containers/`** (`containers.conf`, `registries.conf`, `storage.conf`, `policy.json` and their `*.conf.d/`). On RHEL 10.3 there is no `/etc/containers/registries.conf` | Module 03 looks for `registries.conf` in `/usr/share/containers/` first | 6.0 |
| Main file lookup | `containers.conf` files from `/usr/share`, `/etc` and `~/.config` were **merged** | **Only one main file is read**, the first that exists: `~/.config/containers/<name>.conf`, else `/etc/containers/<name>.conf`, else `/usr/share/containers/<name>.conf`. No merging | A small `~/.config/containers/containers.conf` now hides every system default it does not repeat. Put changes in drop-ins instead | 6.0 |
| Drop-in files | Drop-ins existed for some files (`containers.conf.d`, `registries.conf.d`) | One rule for all three files: `<name>.conf.d/`, `<name>.rootless.conf.d/` and `<name>.rootless.conf.d/<UID>/` under `/usr/share` and `/etc`, then `~/.config/containers/<name>.conf.d/`. Files are sorted by name; a later file wins; a file with the same name in a later directory replaces the earlier one | Course examples use `~/.config/containers/containers.conf.d/50-course.conf`, never a full user `containers.conf` | 6.0 |
| `registries.conf` format | v1 (`[registries.search]`) and v2 (`[[registry]]`, `unqualified-search-registries`) | **v2 only.** v1 fails with "registries.conf must be in v2 format but is in v1" | Module 03 uses v2 syntax only | 6.0 |
| `storage.conf` | `rootless_storage_path` sets rootless storage | `rootless_storage_path` is deprecated; use `graphroot` in a `storage.rootless.conf.d/` drop-in | Not used by the labs; storage stays in `~/.local/share/containers/storage` | 6.0 |
| `/etc/containers/containers.rootless.conf` | Added in 5.7 | Removed again; use `/etc/containers/containers.rootless.conf.d/` | Admin-only | 6.0 |
| Override variables | `CONTAINERS_CONF`, `CONTAINERS_CONF_OVERRIDE`, `CONTAINERS_REGISTRIES_CONF` | Same names, one consistent meaning: `CONTAINERS_<NAME>_CONF` reads only that file, `..._OVERRIDE` is read last. The undocumented `REGISTRIES_CONFIG_PATH` is gone | Handy for testing a config without touching your real one | 6.0 |
| `podman info` store section | Printed the `storage.conf` path (`store.configFile`) | No single path any more, so the field is empty | Do not script against it | 6.0 |

[↑ Back to TOC](#table-of-contents)

### Storage and Volumes

| Area | Podman 4.x/5.x | Podman 6.x | What it means in this course | Since |
|---|---|---|---|---|
| `podman volume prune` | Removed **all** unused volumes, named and anonymous | Removes unused **anonymous** volumes only (Docker behaviour). `--all` gives the old behaviour; `--dry-run` shows what would go | Module 05 cleanup uses `podman volume prune --all` | 6.0 |
| `podman volume ls` filters | Several filters combined with OR | Combined with **AND** (all must match). `label!=` filters are also ANDed across commands | Scripts with two `--filter` flags may now list fewer volumes | 6.0 |
| Renaming volumes | Not possible | `podman volume rename OLD NEW` (not for driver volumes or volumes in use) | Mentioned in Module 05 | 6.1 |
| Volume must exist | `--mount type=volume,src=x` created `x` if missing | Same, plus a `nocreate` mount option that fails instead | Optional safety for Quadlet and scripts | 6.0 |
| Image IDs | Always the SHA-256 of the image config | Still SHA-256 today, but upstream warns that future releases may use other digest types | Treat an image ID as an opaque ID, not as a hash you can recompute (Module 03) | 6.0 |

[↑ Back to TOC](#table-of-contents)

### Quadlet

| Area | Podman 4.x/5.x | Podman 6.x | What it means in this course | Since |
|---|---|---|---|---|
| Unit types | 4.4 `.container`, `.volume`, `.network`, `.kube`; 4.8 `.image`; 5.0 `.pod`; 5.2 `.build`; 5.7 `.artifact` | Same types | Module 11 lists all types | 4.4–5.7 |
| `podman quadlet` commands | 5.6 adds `install`, `list`, `print`, `rm`; 5.7 adds `install --replace`; 5.8 installs `.quadlets` multi-unit files | Same commands; `list` gains the `ls` alias, `--noheading`, a `Pod` column and a `status=` filter | Module 11 teaches `podman quadlet install` first and the manual `cp` + `daemon-reload` way second | 5.6 |
| How installed apps are tracked | A hidden `.app` file recorded the files of an application | Each application is installed into its **own subdirectory** of `~/.config/containers/systemd/` | Easier to see and remove by hand. Apps installed by 5.x keep working; reinstall them to get the new layout | 6.0 |
| Man pages | One page, `podman-systemd.unit(5)` (`man quadlet`) | Split per type: `podman-container.unit(5)`, `podman-pod.unit(5)`, `podman-volume.unit(5)`, `podman-network.unit(5)`, `podman-kube.unit(5)`, `podman-image.unit(5)`, `podman-build.unit(5)`; `podman-systemd.unit(5)` keeps the common parts | Module 11 and the Quadlet cheatsheet link the per-type pages | 6.0 |
| `.volume` keys | `User=`, `Group=`, `Driver=`, `Type=`, `Device=` and others | Adds `UID=` and `GID=` (become `--uid`/`--gid`) and a generic `Options=` | Optional | 6.0 |
| `.container` keys | `Volume=`, `Mount=` with a source | `Mount=` without a source makes an anonymous volume; 6.1 adds `ImageVolume=` (`--image-volume`) | Optional | 6.0 / 6.1 |
| Search paths | `~/.config/containers/systemd/`, `/etc/containers/systemd/users/` and others | Adds `/usr/share/containers/systemd/users/` and `/usr/share/containers/systemd/users/${UID}` for distro-shipped units | The course still installs into `~/.config/containers/systemd/` | 6.0 |
| Generator errors | Written only to `/dev/kmsg` | Also written to stderr, so `systemd-analyze --generators verify` and the `--dryrun` run show them | Quadlet debugging (Modules 11, 13) shows the errors directly | 6.1 |
| `.pod` restart policy | `.pod` units always got `Restart=on-failure` | Your own `Restart=` is honoured | Matters if you set `Restart=` in a `.pod` | 6.0 |
| `generate systemd` | Deprecated since 4.7 | Still deprecated, still present | Use Quadlet; Module 11 mentions `generate systemd` only as history | — |

[↑ Back to TOC](#table-of-contents)

### CLI Behaviour

| Area | Podman 4.x/5.x | Podman 6.x | What it means in this course | Since |
|---|---|---|---|---|
| `podman commit` | Did not pause the container | **Pauses** the container while committing (`--pause=true` by default); `--pause=false` restores the old behaviour | No lab commits a running container | 6.0 |
| `--format '{{json .Labels}}'` (`ps`, `pod ps`, `volume ls`) | A JSON map | A comma-separated `key=value` string, e.g. `"a=b,c=d"` | Use `podman inspect --format '{{json .Config.Labels}}'` when you need a map | 6.0 |
| `podman image trust set` | Used the default policy file implicitly | The new `--signature-policy` option is required for `set` | Not used by the labs | 6.0 |
| `podman inspect` | `MemorySwappiness` was `-1` when unset | `null` when unset | Scripts that test for `-1` need updating | 6.0 |
| `podman run` of checkpoint images | Allowed | Removed for security ([CVE-2026-94603](https://github.com/podman-container-tools/podman/security/advisories/GHSA-2cvf-wqm6-wr9g)); restore checkpoints with `podman container restore` | Not used by the labs | 6.1.3 |
| New options | — | `podman exec --no-session`, `podman ps --filter annotation=`, `podman network rm --ignore` (6.1), `--tls-details`, `podman image ls --format json` gains `Repository` and `Tag` | `network rm --ignore` makes cleanup idempotent | 6.0 / 6.1 |

[↑ Back to TOC](#table-of-contents)

### Unchanged but Often Asked

These did **not** change in Podman 6, so the course teaches them the same way for 5.x and 6.x:

| Area | Status in Podman 6 |
|---|---|
| Single rootless container networking | pasta, as in 5.x |
| Quadlet unit file syntax | Unchanged; units written for 5.x run on 6.x |
| `podman generate systemd` | Still deprecated, still present |
| `podman compose` | Still a wrapper that runs an external provider (`podman-compose` or `docker-compose`) |
| Pull policy (`--pull`, `Pull=`) and short-name mode | Unchanged; RHEL 10.3 ships `short-name-mode="enforcing"` |
| Log driver and events logger | `journald` by default on RHEL |
| `podman auto-update` and `AutoUpdate=` | Unchanged |
| Secret drivers | `file` (default), `pass`, `shell`; unchanged |
| `podman kube play` / `kube generate` | 6.1: `kube generate` writes a `livenessProbe` for a container healthcheck, and `kube play` rejects YAML that maps the same `hostPort` twice |

[↑ Back to TOC](#table-of-contents)

### podman machine (Brief)

The course runs Podman natively on RHEL, so `podman machine` is out of scope. If you also use it on a laptop:

- Linux `podman machine` VMs now mount host volumes with systemd; volume mounts in existing Linux VMs break and **the VM must be recreated** (6.0).
- All `podman machine` commands work on VMs from every provider; `podman machine list --all-providers` is gone (6.0).
- The default provider on macOS is `libkrun` (6.0). New commands: `podman machine os update` (6.0), `podman machine restart` (6.1).
- The VM mounts your `~/.config/containers` at `/etc/containers` inside the VM, so your config drop-ins apply there too (6.0).

[↑ Back to TOC](#table-of-contents)

## Pre-upgrade and Post-upgrade Checklist

### Before You Upgrade (on Podman 5.x)

1. Record the baseline. Podman 6 needs `sqlite`, `netavark`, `pasta` and `v2`:

   ```bash
   podman --version
   podman info --format 'db={{.Host.DatabaseBackend}} net={{.Host.NetworkBackend}} rootless={{.Host.RootlessNetworkCmd}} cgroups={{.Host.CgroupsVersion}}'
   # expected: db=sqlite net=netavark rootless=pasta cgroups=v2
   ```

2. If the database is `boltdb`, migrate it while you can still roll back (Podman 5.8 or later):

   ```bash
   podman system migrate --migrate-db
   podman info --format '{{.Host.DatabaseBackend}}'   # now: sqlite
   ```

3. If cgroups is `v1`, switch the host to cgroups v2 (admin, one-time: `systemd.unified_cgroup_hierarchy=1` on the kernel command line, then reboot). Podman 6 will not start otherwise.

4. If the network backend is `cni`, recreate your networks under netavark. CNI networks cannot be converted in place: note each network's settings (`podman network inspect`), and plan to recreate the networks and the containers that use them. A `podman system reset` (deletes everything) is the clean way on a lab host.

5. Find slirp4netns settings and remove them:

   ```bash
   grep -rn -E 'slirp4netns|network_cmd_path|network_cmd_options' ~/.config/containers/ 2>/dev/null
   grep -rn -E 'slirp4netns|--network-cmd-path' ~/.config/containers/systemd/ ~/bin 2>/dev/null
   ```

   Replace `--network slirp4netns[:...]` with `--network pasta[:...]` (or a user-defined network), and `Network=slirp4netns` in Quadlet units with `Network=pasta`.

6. Turn a full user `containers.conf` into a drop-in. Keep only the keys you changed:

   ```bash
   mkdir -p ~/.config/containers/containers.conf.d
   # copy ONLY your own settings (with their [section] headers) into the drop-in
   ${EDITOR:-vi} ~/.config/containers/containers.conf.d/50-local.conf
   mv ~/.config/containers/containers.conf ~/.config/containers/containers.conf.bak
   ```

   Do the same for `~/.config/containers/storage.conf` (`storage.conf.d/`). For `registries.conf`, a user file already replaced the system file in 5.x; prefer a drop-in in `~/.config/containers/registries.conf.d/` so you keep the distro defaults.

7. Check that every `registries.conf` you own uses v2 syntax (`unqualified-search-registries = [...]` and `[[registry]]` tables, no `[registries.search]`):

   ```bash
   grep -rln '\[registries\.' ~/.config/containers/ 2>/dev/null   # any hit is v1 syntax
   ```

8. Find scripts that rely on the old behaviour: `podman volume prune` (add `--all` if it should remove named volumes), `{{json .Labels}}` parsing, `iptables` checks, `{{.Host.Slirp4NetNS}}` templates.

9. List networks that talk to each other. Under Podman 6 two user-defined bridge networks are isolated by default; every network on either side of that traffic needs `--opt isolate=false` (or `Options=isolate=false` in a `.network` unit). Setting it on one side only is not enough.

[↑ Back to TOC](#table-of-contents)

### After You Upgrade (on Podman 6.x)

1. Re-run the baseline check. It should print `db=sqlite net=netavark rootless=pasta cgroups=v2`:

   ```bash
   podman --version
   podman info --format 'db={{.Host.DatabaseBackend}} net={{.Host.NetworkBackend}} rootless={{.Host.RootlessNetworkCmd}} cgroups={{.Host.CgroupsVersion}} forwarder={{.Host.RootlessPortForwarder}}'
   ```

2. Migrate containers created under older versions (also fixes containers that still reference slirp4netns):

   ```bash
   podman system migrate
   ```

3. Confirm which config files are in use. The defaults now come from `/usr/share/containers/`:

   ```bash
   ls /usr/share/containers/ /etc/containers/ ~/.config/containers/ 2>/dev/null
   ls ~/.config/containers/*.conf 2>/dev/null   # any file listed here hides the system file of that name
   ```

4. Recreate **both** networks that must talk to each other with isolation off, then re-test them:

   ```bash
   podman network create --opt isolate=false appnet
   podman network create --opt isolate=false dbnet
   ```

5. Check firewall rules with nftables, inside the rootless network namespace (rules exist only while a container uses a bridge network):

   ```bash
   podman unshare --rootless-netns nft list ruleset   # look for "table inet netavark"
   ```

6. Update cleanup habits: `podman volume prune` now keeps named volumes; use `podman volume prune --all` (try `--dry-run` first).

7. Reinstall Quadlet applications that were installed with `podman quadlet install` on 5.x if you want the new subdirectory layout, then check them:

   ```bash
   podman quadlet list
   /usr/libexec/podman/quadlet -user -dryrun   # generator errors now also go to stderr
   ```

8. If you use `podman machine` on Linux, recreate the VM (`podman machine rm`, then `podman machine init`).

[↑ Back to TOC](#table-of-contents)

## Where the Course Covers Each Change

| Change | Module |
|---|---|
| Podman 6 baseline check (sqlite, netavark, pasta, cgroups v2), version matrix, `podman system migrate --migrate-db` | [00 Setup](00-setup.md) |
| Rootless model, pasta as the only rootless helper, `RootlessNetworkCmd` | [01 Containers 101](01-containers-101.md) |
| `registries.conf` in `/usr/share/containers/` plus drop-ins, v2 syntax, image ID vs digest | [03 Images and Registries](03-images-registries.md) |
| `podman volume prune --all`, `volume rename` | [05 Storage](05-storage.md) |
| netavark only, nftables, bridge `isolate=strict`, `--opt isolate=false`, rootless port forwarder | [06 Networking](06-networking.md) |
| Pods and the infra container (unchanged in Podman 6) | [07 Pods](07-pods.md) |
| Build-cache pruning (`image prune --build-cache`), build-container cleanup (`system prune --build`), `volume prune` callout | [08 Building Images](08-building-images.md) |
| `kube play` / `kube generate` naming, 6.1 `livenessProbe` and duplicate `hostPort` rejection, `podman quadlet install --application` | [10 Play Kube](10-play-kube.md) |
| `podman quadlet install/list/print/rm`, unit types, per-type man pages, subdirectory tracking | [11 Quadlet](11-quadlet.md) |
| Quadlet generator dry run, nftables instead of iptables | [13 Troubleshooting](13-troubleshooting.md) |
| `podman auto-update` and `AutoUpdate=` (unchanged in Podman 6) | [14 Auto-updates](14-autoupdate.md) |

[↑ Back to TOC](#table-of-contents)

## Checkpoint

- You can run the `podman info` baseline check and explain each of the four values.
- You can name the five things Podman 6 removed (cgroups v1, BoltDB, CNI, iptables, slirp4netns).
- You can explain why a one-line `~/.config/containers/containers.conf` breaks a Podman 6 host, and how a drop-in avoids it.
- You know which flag restores the old behaviour of `podman volume prune` and of bridge network isolation.

[↑ Back to TOC](#table-of-contents)

## Sources

- Podman release notes (all versions): https://github.com/containers/podman/blob/main/RELEASE_NOTES.md
- Podman v6.0.0 release: https://github.com/podman-container-tools/podman/releases/tag/v6.0.0
- Podman v6.1.0 release: https://github.com/podman-container-tools/podman/releases/tag/v6.1.0
- Podman 6 configuration file changes (Podman blog, 2026-06-22): https://blog.podman.io/2026/06/podman-6-configuration-file-changes/
- Netavark releases (2.0 removes iptables and makes isolation strict; 2.1): https://github.com/containers/netavark/releases
- Man pages on a Podman 6 host: `man podman-systemd.unit` (and `podman-container.unit`, `podman-volume.unit`, ...), `man containers.conf`, `man containers-registries.conf`, `man containers-storage.conf`, `man podman-network-create`, `man podman-quadlet-install`

[↑ Back to TOC](#table-of-contents)

---

© 2026 UncleJS — Licensed under [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/)
