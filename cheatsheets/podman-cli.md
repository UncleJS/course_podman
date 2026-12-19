# Podman CLI Cheat Sheet
[![CC BY-NC-SA 4.0](https://img.shields.io/badge/License-CC%20BY--NC--SA%204.0-lightgrey)](../LICENSE.md)
[![RHEL 10](https://img.shields.io/badge/platform-RHEL%2010-red)](https://access.redhat.com/products/red-hat-enterprise-linux)
[![Podman](https://img.shields.io/badge/Podman-rootless-purple)](https://podman.io)

<a id="table-of-contents"></a>

## Table of Contents

- [Containers](#containers)
- [Images](#images)
- [Port Publishing](#port-publishing)
- [Networks](#networks)
- [Volumes](#volumes)
- [Pods](#pods)
- [Secrets](#secrets)

## Containers

```bash
podman run --rm <image> <cmd>                       # run a one-shot container
podman run -d --name <name> <image>                 # run in background with a stable name
podman ps -a                                        # list containers (including stopped)
podman logs <name>                                  # show container logs
podman exec -it <name> sh                           # run a shell in a running container
podman stop <name>                                  # stop a running container
podman rm -f <name>                                  # force remove container
```

[↑ Back to TOC](#table-of-contents)

## Images

```bash
podman pull <image>                                 # download an image
podman build -t localhost/<name>:<tag> .             # build from Containerfile in current dir
podman tag localhost/<name>:<tag> <registry>/<ns>/<name>:<tag>  # add another name
podman push <registry>/<ns>/<name>:<tag>             # upload to a registry
podman image history <image>                         # show layer history
podman images                                       # list local images
podman images --digests                             # show the registry digest for each image
podman pull <image>@sha256:<digest>                 # pull that exact image; do not add a second sha256:
podman inspect <image-or-container>                 # show JSON metadata
podman rmi <image>                                   # remove an image from local storage

# Cleanup
podman image prune          # dangling images only; -a removes unused images
podman system prune         # stopped containers, unused networks, dangling images; not volumes
podman system prune --volumes  # also unused volumes (data loss)
podman volume prune --dry-run  # list what a volume prune would remove (Podman 6)
podman volume prune         # unused anonymous volumes only (Podman 6); --all adds named volumes
podman image prune --build-cache  # also remove RUN --mount=type=cache build caches
```

> **Changed in Podman 6:** `podman volume prune` no longer removes named volumes unless you pass `--all`. On Podman 5.x it removed every unused volume. See [Appendix 95](../modules/95-podman-6-changes.md).

```bash
```

[↑ Back to TOC](#table-of-contents)

## Port Publishing

```bash
podman run -d -p 127.0.0.1:10120:80 <image>       # loopback only (course default)
podman run -d -p 10120:80 <image>                 # all interfaces: reachable from the LAN
podman run -d -p 127.0.0.1:10120:80 -p 127.0.0.1:10128:443 <image>  # multiple ports
podman run -d -p 127.0.0.1:10124:53/udp <image>   # UDP port
podman run -d -p 127.0.0.1::80 <image>            # random host port (outside 10120-10128)
podman port <name>                                # show active port mappings
podman inspect <name> --format '{{json .NetworkSettings.Ports}}'  # show raw port mapping JSON
```

[↑ Back to TOC](#table-of-contents)

## Networks

```bash
# Create / list / inspect / remove
podman network create <net>                                 # create a user-defined network
podman network create --internal <net>                          # no outbound access
podman network create --subnet 172.28.0.0/24 --gateway 172.28.0.1 <net>  # create a network
podman network create --opt isolate=false <net>             # allow traffic to other non-isolated networks (Podman 5.x behaviour)
podman network ls                                          # list networks
podman network inspect <net>                               # show network details
podman network rm <net>                                    # remove the network
podman network rm -i <net>                                 # no error if it is already gone (6.1+)
podman network rm -f <net>                                 # also remove containers using it

# Connect / disconnect a running container
podman network connect <net> <name>                         # attach an existing container
podman network connect --alias <alias> <net> <name>         # attach with a DNS alias on that network
podman network disconnect <net> <name>                      # detach an existing container

# Which networks is a container on?
podman inspect <name> --format '{{json .NetworkSettings.Networks}}'  # show network attachments

# Container IP per network
podman inspect <name> --format '{{range $n,$v := .NetworkSettings.Networks}}{{$n}}: {{$v.IPAddress}}{{"\n"}}{{end}}'  # inspect container/image metadata

# Which containers are on a network?
podman network inspect <net> --format '{{range $id,$c := .Containers}}{{$c.Name}} {{end}}'  # list container names

# Check DNS state of a network
podman network inspect <net> --format '{{.DNSEnabled}}'      # true if container name DNS works

# Live DNS lookup from a debug container
podman run --rm --network <net> docker.io/library/alpine:latest sh -lc 'getent hosts <target>'  # run a container

# All container IPs (quick overview)
podman ps -q | xargs -I{} podman inspect {} --format '{{.Name}}: {{range .NetworkSettings.Networks}}{{.IPAddress}} {{end}}'  # list containers
```

[↑ Back to TOC](#table-of-contents)

## Volumes

```bash
podman volume create <vol>  # create a volume
podman volume ls  # list volumes
podman volume inspect <vol>  # inspect a volume
podman volume rename <old> <new>  # rename an unused volume (6.1+)
podman volume rm <vol>  # remove a volume and its data
```

[↑ Back to TOC](#table-of-contents)

## Pods

```bash
podman pod create --name <pod> -p 127.0.0.1:10120:80  # create a pod (ports go on the pod)
podman pod ps  # list pods
podman ps -a --pod  # containers with their pod, including the infra container
podman kube generate <pod> > pod.yaml  # export as Kubernetes YAML (old name: generate kube)
podman kube play pod.yaml  # create from Kubernetes YAML (old name: play kube)
podman pod rm -f <pod>                               # stop and remove pod + containers
```

[↑ Back to TOC](#table-of-contents)

## Secrets

```bash
podman secret create <name> -  # create a secret
podman secret ls  # list secrets
podman run --secret <name> <image>  # mounted at /run/secrets/<name>, mode 0444
podman secret rm -i <name>  # remove; -i ignores a missing secret
```

[↑ Back to TOC](#table-of-contents)

---

© 2026 UncleJS — Licensed under [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/)
