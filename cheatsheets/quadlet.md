# Quadlet Cheat Sheet
[![CC BY-NC-SA 4.0](https://img.shields.io/badge/License-CC%20BY--NC--SA%204.0-lightgrey)](../LICENSE.md)
[![RHEL 10](https://img.shields.io/badge/platform-RHEL%2010-red)](https://access.redhat.com/products/red-hat-enterprise-linux)
[![Podman](https://img.shields.io/badge/Podman-rootless-purple)](https://podman.io)

<a id="table-of-contents"></a>

## Table of Contents

- [Files](#files)
- [Generated unit names](#generated-unit-names)
- [Workflow](#workflow)
- [Boot Start](#boot-start)
- [Keys you will type](#keys-you-will-type)

## Files

Rootless Quadlet files live in `~/.config/containers/systemd/` (or a subdirectory of it). `podman quadlet install` puts them there for you.

| Extension | Becomes | Man page (Podman 6) |
|---|---|---|
| `name.container` | `name.service` | `podman-container.unit(5)` |
| `name.pod` | `name-pod.service` | `podman-pod.unit(5)` |
| `name.kube` | `name.service` | `podman-kube.unit(5)` |
| `name.image` | `name-image.service` (pull) | `podman-image.unit(5)` |
| `name.build` | `name-build.service` (build) | `podman-build.unit(5)` |
| `name.network` | `name-network.service` | `podman-network.unit(5)` |
| `name.volume` | `name-volume.service` | `podman-volume.unit(5)` |
| `name.artifact` | `name-artifact.service` (5.7+) | `podman-systemd.unit(5)` |

Common keys (`[Unit]`, `[Service]`, `[Install]`, drop-ins) stay in `podman-systemd.unit(5)`. On Podman 5.x everything is in `podman-systemd.unit(5)`. See [Appendix 95](../modules/95-podman-6-changes.md).

[↑ Back to TOC](#table-of-contents)

## Generated unit names

`systemctl --user status` uses the generated name. Only `.container` and `.kube` keep the plain stem:

```bash
systemctl --user status hello-nginx.service          # hello-nginx.container
systemctl --user status capnet-network.service       # capnet.network
systemctl --user status mariadb-data-volume.service  # mariadb-data.volume
systemctl --user status webpod.service               # webpod.kube
```

[↑ Back to TOC](#table-of-contents)

## Workflow

```bash
podman quadlet install <file>.container        # copy into ~/.config/containers/systemd/ + daemon-reload
podman quadlet install --replace <file>.container   # overwrite an installed copy
podman quadlet install --application app a.kube a.yaml   # several files as one app (subdirectory app/)
podman quadlet list                            # NAME, UNIT NAME, PATH, STATUS, APPLICATION
podman quadlet print <name>.container          # show the installed file
podman quadlet rm <name>.container             # remove it + daemon-reload
podman quadlet rm --recursive app              # remove a whole application

systemctl --user start <name>.service
systemctl --user status <name>.service
journalctl --user -u <name>.service -n 100 --no-pager
/usr/lib/systemd/user-generators/podman-user-generator --dryrun   # what systemd will see
```

`podman quadlet` needs Podman 5.6 or later. On older versions, `cp` the files to `~/.config/containers/systemd/` and run `systemctl --user daemon-reload`.

[↑ Back to TOC](#table-of-contents)

## Boot Start

Generated Quadlet units are transient. `systemctl --user enable` does not persist them. The generator applies `[Install]` at `daemon-reload`.

```ini
[Install]
WantedBy=default.target
```

```bash
sudo loginctl enable-linger "$USER"
systemctl --user daemon-reload
```

`Restart=unless-stopped` is not a systemd value. Use `Restart=on-failure` or `Restart=always`.

[↑ Back to TOC](#table-of-contents)

## Keys you will type

| Key | Meaning |
|---|---|
| `Image=` | image reference; pin with `@sha256:<hex>` |
| `PublishPort=` | `-p`; use `127.0.0.1:10120:80` for loopback |
| `Network=` | join a `.network` unit |
| `Volume=` | mount a `.volume` unit or a named volume |
| `Secret=` | file mount at `/run/secrets/<name>` (not an env var) |
| `DropCapability=ALL` | `--cap-drop=ALL` (`CapDrop=` is rejected) |
| `AddCapability=` | `--cap-add` |
| `NoNewPrivileges=true` | block setuid escalation |
| `Notify=healthy` | the unit stays `activating` until the first healthcheck passes |
| `HealthOnFailure=kill` | kill the container when it turns unhealthy, so `Restart=` acts |
| `AutoUpdate=registry` | label for `podman auto-update` |

[↑ Back to TOC](#table-of-contents)

---

© 2026 UncleJS — Licensed under [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/)
