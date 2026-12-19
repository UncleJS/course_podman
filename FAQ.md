# FAQ / Gotchas
[![CC BY-NC-SA 4.0](https://img.shields.io/badge/License-CC%20BY--NC--SA%204.0-lightgrey)](./LICENSE.md)
[![RHEL 10](https://img.shields.io/badge/platform-RHEL%2010-red)](https://access.redhat.com/products/red-hat-enterprise-linux)
[![Podman](https://img.shields.io/badge/Podman-rootless-purple)](https://podman.io)

This file collects common failure modes and the fastest fixes.

<a id="table-of-contents"></a>

## Table of Contents

- [Rootless: "permission denied" publishing port 80](#rootless-permission-denied-publishing-port-80)
- [Container name DNS does not work](#container-name-dns-does-not-work)
- [SELinux: bind mounts fail with permission denied (Fedora/RHEL)](#selinux-bind-mounts-fail-with-permission-denied-fedorarhel)
- [Local registry lab fails with TLS/HTTPS errors](#local-registry-lab-fails-with-tlshttps-errors)
- [HEALTHCHECK missing after build](#healthcheck-missing-after-build)
- [`exec format error`](#exec-format-error)
- [Quadlet service does not exist after adding a file](#quadlet-service-does-not-exist-after-adding-a-file)

## Rootless: "permission denied" publishing port 80

Rootless users typically cannot bind ports below 1024.

Fix options:

- Use a high port (recommended for labs): `-p 127.0.0.1:10120:80`
- If you own the system, lower the unprivileged port start:

```bash
sudo sysctl -w net.ipv4.ip_unprivileged_port_start=80  # allow low ports for rootless (system-wide)
```

See: `modules/06-networking.md`

[↑ Back to TOC](#table-of-contents)

## Container name DNS does not work

Container DNS names work on user-defined networks (DNS enabled). They do not work for rootless containers started without `--network` (each gets its own pasta network stack) or on the built-in `podman` network (DNS disabled).

On Podman 6, containers on two **different** user-defined networks cannot reach each other at all, not even by IP: bridge networks are isolated by default (`isolate=strict`). Put both containers on one network, or connect one of them to both. See [Appendix 95](modules/95-podman-6-changes.md).

Fix:

```bash
podman network create appnet  # create a network
podman run --network appnet ...  # run a container
```

See: `modules/06-networking.md`

[↑ Back to TOC](#table-of-contents)

## SELinux: bind mounts fail with permission denied (Fedora/RHEL)

If SELinux is enforcing, bind mounts may require labels.

Fix patterns:

- Private mount: `-v ./dir:/mnt:Z`
- Shared mount: `-v ./dir:/mnt:z`

See: `modules/05-storage.md`

[↑ Back to TOC](#table-of-contents)

## Local registry lab fails with TLS/HTTPS errors

Some Podman configs treat an HTTP registry as insecure and require explicit configuration.

For the learning lab only:

```bash
podman push --tls-verify=false localhost:10128/alpine:course  # push an image to a registry
```

See: `modules/03-images-registries.md`

[↑ Back to TOC](#table-of-contents)

## HEALTHCHECK missing after build

Podman warns that `HEALTHCHECK` metadata is not stored in the OCI image format.

Fix options:

- Build in docker format when you need the healthcheck stored in the image:

```bash
podman build --format docker -t localhost/myapp:1 .  # build an image
```

- Or define a runtime healthcheck using `podman run --health-*` flags.

See: `modules/08-building-images.md`, `examples/build/hello-bun/README.md`

[↑ Back to TOC](#table-of-contents)

## `exec format error`

This almost always means an architecture mismatch (built for amd64, running on arm64, or vice versa).

Fix:

- Build on the target architecture, or
- Use a platform-aware build workflow (advanced topic)

See: `modules/08-building-images.md`, `examples/build/hello-go/README.md`

[↑ Back to TOC](#table-of-contents)

## Quadlet service does not exist after adding a file

Quadlet units are generated at reload time.

Fix:

```bash
systemctl --user daemon-reload  # regenerate units from files
systemctl --user status <unit>  # show service status
```

See: `modules/11-quadlet.md`

[↑ Back to TOC](#table-of-contents)

---

© 2026 UncleJS — Licensed under [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/)
