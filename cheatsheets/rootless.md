# Rootless Cheat Sheet
[![CC BY-NC-SA 4.0](https://img.shields.io/badge/License-CC%20BY--NC--SA%204.0-lightgrey)](../LICENSE.md)
[![RHEL 10](https://img.shields.io/badge/platform-RHEL%2010-red)](https://access.redhat.com/products/red-hat-enterprise-linux)
[![Podman](https://img.shields.io/badge/Podman-rootless-purple)](https://podman.io)

<a id="table-of-contents"></a>

## Table of Contents

- [Key Idea](#key-idea)
- [Useful Checks](#useful-checks)
- [Common Paths](#common-paths)
- [Boot Start for systemd User Services](#boot-start-for-systemd-user-services)
- [Gotchas](#gotchas)

## Key Idea

Rootless Podman runs as your user and uses user namespaces.

[↑ Back to TOC](#table-of-contents)

## Useful Checks

```bash
podman info  # show Podman host configuration
grep "^$USER:" /etc/subuid /etc/subgid  # filter output
podman unshare id  # run a command inside the user namespace
podman unshare cat /proc/self/uid_map  # container UID 0 is your UID; UID 1 is the start of the subuid range
podman info --format '{{.Host.RootlessNetworkCmd}}'  # pasta (the only option on Podman 6)
podman info --format '{{.Host.RootlessPortForwarder}}'  # rootlessport by default (Podman 6 only)
podman info --format '{{.Host.DatabaseBackend}} {{.Host.CgroupsVersion}}'  # sqlite v2 on Podman 6
```

[↑ Back to TOC](#table-of-contents)

## Common Paths

- storage: `~/.local/share/containers/`
- runtime: `/run/user/<uid>/containers/`
- default registry auth (lost on reboot): `${XDG_RUNTIME_DIR}/containers/auth.json`
- auth that survives reboot: `podman login --authfile "$HOME/.config/containers/auth.json"`

[↑ Back to TOC](#table-of-contents)

## Boot Start for systemd User Services

```bash
sudo loginctl enable-linger "$USER"  # allow user services to start at boot
```

[↑ Back to TOC](#table-of-contents)

## Gotchas

- Host ports below 1024 fail for a rootless user. Publish a high port.
- A container started without `--network` gets its own pasta network stack: no container DNS, no access to other containers except through published ports. Use a user-defined network for multi-container apps.
- On Podman 6, user-defined bridge networks cannot reach each other, even by IP (`isolate=strict`). See [Appendix 95](../modules/95-podman-6-changes.md).
- `:Z` on a bind mount is private to one container. `podman unshare` shows ownership from the container's user namespace.

[↑ Back to TOC](#table-of-contents)

---

© 2026 UncleJS — Licensed under [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/)
