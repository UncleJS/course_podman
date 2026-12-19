# Troubleshooting Cheat Sheet
[![CC BY-NC-SA 4.0](https://img.shields.io/badge/License-CC%20BY--NC--SA%204.0-lightgrey)](../LICENSE.md)
[![RHEL 10](https://img.shields.io/badge/platform-RHEL%2010-red)](https://access.redhat.com/products/red-hat-enterprise-linux)
[![Podman](https://img.shields.io/badge/Podman-rootless-purple)](https://podman.io)

<a id="table-of-contents"></a>

## Table of Contents

- [Debug loop](#debug-loop)
- [Exit codes](#exit-codes)
- [Symptom to fix](#symptom-to-fix)
- [Quadlet](#quadlet)

## Debug loop

1. What state is it in? `podman ps -a`
2. What did it print? `podman logs <name>` (journald still has logs after `--rm`)
3. What was it told to do? `podman inspect <name>`
4. Change one thing and repeat.

```bash
podman ps -a
podman logs <name>
podman inspect <name> --format '{{.State.Status}} {{.State.ExitCode}}'
journalctl --user -u <service>.service -n 100 --no-pager
```

[↑ Back to TOC](#table-of-contents)

## Exit codes

| Code | Meaning |
|---|---|
| 0 | clean exit |
| 125 | Podman itself failed (the container may not exist) |
| 126 | command found, not executable |
| 127 | command not found |
| 137 | SIGKILL, often OOM |
| 143 | SIGTERM (`podman stop`) |

A rootless port conflict makes `podman run` exit 126 (`pasta failed ... Address already in use`) and leaves the container in **Created** state with empty logs. Remove it (`podman rm -f <name>`) or retry with `--replace`, or the next `podman run --name <name>` fails with exit 125 because the name is taken.

[↑ Back to TOC](#table-of-contents)

## Symptom to fix

| Symptom | Look at | Fix |
|---|---|---|
| container exits immediately, code 127 | `podman inspect` command / Args | override the command; do not rebuild the image |
| name does not resolve | default `podman` network | user-defined network (DNS is off on the default network) |
| published port, curl fails | `HostIp` in inspect; `podman unshare --rootless-netns nft list ruleset` (bridge networks) | `127.0.0.1` binds are local-only; firewalld: `firewall-cmd --list-all` |
| containers on two networks cannot talk | `podman inspect <name> --format '{{json .NetworkSettings.Networks}}'` | Podman 6 isolates bridge networks (`isolate=strict`): put both on one network or `podman network connect` |
| permission denied on a bind mount | `sudo ausearch -m avc -ts recent` | `:Z` or `:z`. `:Z` relabels the whole tree |
| data gone after `podman rm` | writable layer | named volume. Anonymous volumes survive `rm` and go away with `rm -v` |
| Quadlet unit missing | generator dry-run, `podman quadlet list` | `podman quadlet install <file>` (or copy to `~/.config/containers/systemd/` and `daemon-reload`) |
| service not up at boot | `Linger=` | `loginctl enable-linger` and `WantedBy=default.target`. Do not `systemctl enable` a Quadlet unit |

[↑ Back to TOC](#table-of-contents)

## Quadlet

```bash
/usr/lib/systemd/user-generators/podman-user-generator --dryrun   # errors name the file and key
podman quadlet list
systemctl --user daemon-reload
systemctl --user status <name>.service
journalctl --user -u <name>.service -n 200 --no-pager
```

Service names: `x.container` and `x.kube` → `x.service`; `x.pod` → `x-pod.service`; `x.network`, `x.volume`, `x.image`, `x.build`, `x.artifact` → `x-network.service`, `x-volume.service`, `x-image.service`, `x-build.service`, `x-artifact.service`.

In Podman 6 the generator also prints errors to stderr (6.1). See [Appendix 95](../modules/95-podman-6-changes.md).

[↑ Back to TOC](#table-of-contents)

---

© 2026 UncleJS — Licensed under [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/)
