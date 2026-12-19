# Module 6: Networking (Ports, DNS, User-Defined Networks)
[![CC BY-NC-SA 4.0](https://img.shields.io/badge/License-CC%20BY--NC--SA%204.0-lightgrey)](../LICENSE.md)
[![RHEL 10](https://img.shields.io/badge/platform-RHEL%2010-red)](https://access.redhat.com/products/red-hat-enterprise-linux)
[![Podman](https://img.shields.io/badge/Podman-rootless-purple)](https://podman.io)

<a id="table-of-contents"></a>

## Table of Contents

- [Learning Goals](#learning-goals)
- [Minimum Path (If You Are Short on Time)](#minimum-path-if-you-are-short-on-time)
- [1 How Container Networking Works (Mental Model)](#1-how-container-networking-works-mental-model)
  - [1.1 The Four Network Drivers](#11-the-four-network-drivers)
- [2 Rootless Networking In Depth](#2-rootless-networking-in-depth)
  - [2.1 User-Mode Networking Helpers](#21-user-mode-networking-helpers)
  - [2.2 What Rootless Networking Cannot Do (by default)](#22-what-rootless-networking-cannot-do-by-default)
  - [2.3 Allowing Privileged Ports for Rootless (When Needed)](#23-allowing-privileged-ports-for-rootless-when-needed)
- [3 Port Publishing](#3-port-publishing)
  - [3.1 Basic Port Mapping](#31-basic-port-mapping)
  - [3.2 Bind to a Specific Host Address](#32-bind-to-a-specific-host-address)
  - [3.3 Multiple Port Mappings](#33-multiple-port-mappings)
  - [3.4 UDP Port Mapping](#34-udp-port-mapping)
  - [3.5 Random Host Port (Ephemeral)](#35-random-host-port-ephemeral)
  - [3.6 Inspect Published Ports](#36-inspect-published-ports)
- [4 The Default Network vs User-Defined Networks](#4-the-default-network-vs-user-defined-networks)
  - [4.1 Why the Default Network Is Not Enough](#41-why-the-default-network-is-not-enough)
  - [4.2 Creating a User-Defined Network](#42-creating-a-user-defined-network)
  - [4.3 Custom Subnet and Gateway](#43-custom-subnet-and-gateway)
  - [4.4 Internal Networks (No External Access)](#44-internal-networks-no-external-access)
  - [4.5 Remove a Network](#45-remove-a-network)
  - [4.6 Bridge Networks Are Isolated From Each Other](#46-bridge-networks-are-isolated-from-each-other)
- [5 Container DNS and Service Discovery](#5-container-dns-and-service-discovery)
  - [5.1 How It Works](#51-how-it-works)
  - [5.2 Basic DNS Lab](#52-basic-dns-lab)
  - [5.3 Network Aliases](#53-network-aliases)
  - [5.4 Multiple Containers Sharing an Alias (Load-Balancing Pattern)](#54-multiple-containers-sharing-an-alias-load-balancing-pattern)
  - [5.5 Custom DNS Servers](#55-custom-dns-servers)
- [6 Connecting Containers to Multiple Networks](#6-connecting-containers-to-multiple-networks)
  - [6.1 Multi-Network Example](#61-multi-network-example)
  - [6.2 Disconnect from a Network Without Stopping](#62-disconnect-from-a-network-without-stopping)
- [7 Inspecting Network State](#7-inspecting-network-state)
  - [7.1 List All Networks](#71-list-all-networks)
  - [7.2 Detailed Network Info](#72-detailed-network-info)
  - [7.3 Which Network Is a Container On?](#73-which-network-is-a-container-on)
  - [7.4 Show Container IP Address](#74-show-container-ip-address)
  - [7.5 View Interfaces Inside a Running Container](#75-view-interfaces-inside-a-running-container)
  - [7.6 Host-Side View](#76-host-side-view)
- [8 Network Drivers — Deeper Look](#8-network-drivers--deeper-look)
  - [8.1 Bridge (Default)](#81-bridge-default)
  - [8.2 None (No Networking)](#82-none-no-networking)
  - [8.3 Host](#83-host)
  - [8.4 macvlan (Requires Root or Capabilities)](#84-macvlan-requires-root-or-capabilities)
- [9 Network Security Patterns](#9-network-security-patterns)
  - [9.1 The Principle: Expose Nothing You Don't Need To](#91-the-principle-expose-nothing-you-dont-need-to)
  - [9.2 Segment Networks by Trust Zone](#92-segment-networks-by-trust-zone)
  - [9.3 Combine with `--internal` Flag](#93-combine-with---internal-flag)
  - [9.4 Use `--network-alias` for Service Contracts](#94-use---network-alias-for-service-contracts)
  - [9.5 Avoid Publishing to 0.0.0.0 Unnecessarily](#95-avoid-publishing-to-0000-unnecessarily)
- [10 Full Lab: Three-Tier Isolated Stack](#10-full-lab-three-tier-isolated-stack)
  - [Step 1 — Create Networks](#step-1--create-networks)
  - [Step 2 — Start the "DB"](#step-2--start-the-db)
  - [Step 3 — Start the "App"](#step-3--start-the-app)
  - [Step 4 — Start the Reverse Proxy](#step-4--start-the-reverse-proxy)
  - [Step 5 — Verify Connectivity](#step-5--verify-connectivity)
  - [Step 6 — Cleanup](#step-6--cleanup)
- [11 Connecting Containers to Pods on a Network](#11-connecting-containers-to-pods-on-a-network)
- [12 Networking in Quadlet (systemd) Deployments](#12-networking-in-quadlet-systemd-deployments)
  - [12.1 Declare a Network Unit](#121-declare-a-network-unit)
  - [12.2 Reference the Network in a Container Unit](#122-reference-the-network-in-a-container-unit)
- [13 Troubleshooting Networking](#13-troubleshooting-networking)
  - [13.1 Symptom: Container Cannot Reach Another Container by Name](#131-symptom-container-cannot-reach-another-container-by-name)
  - [13.2 Symptom: Cannot Connect Even Though DNS Resolves](#132-symptom-cannot-connect-even-though-dns-resolves)
  - [13.3 Symptom: Port Published But Cannot Reach from Host](#133-symptom-port-published-but-cannot-reach-from-host)
  - [13.4 Symptom: `nc` or `wget` Not Available in Container](#134-symptom-nc-or-wget-not-available-in-container)
  - [13.5 Symptom: Container Cannot Reach the Internet](#135-symptom-container-cannot-reach-the-internet)
  - [13.6 Symptom: Sporadic Connection Failures (Rootless)](#136-symptom-sporadic-connection-failures-rootless)
  - [13.7 Symptom: Two Networks Cannot Talk, Even by IP](#137-symptom-two-networks-cannot-talk-even-by-ip)
  - [13.8 Useful Debugging One-Liners](#138-useful-debugging-one-liners)
- [14 Common Patterns Reference](#14-common-patterns-reference)
  - [Pattern A — Single Shared App Network (Simple Stack)](#pattern-a--single-shared-app-network-simple-stack)
  - [Pattern B — Segmented Networks (Recommended for Production)](#pattern-b--segmented-networks-recommended-for-production)
  - [Pattern C — Debug Sidecar (Ephemeral)](#pattern-c--debug-sidecar-ephemeral)
  - [Pattern D — One-Time Migration Container](#pattern-d--one-time-migration-container)
- [Checkpoint](#checkpoint)
- [Quick Quiz](#quick-quiz)
- [Further Reading](#further-reading)

[↑ Back to TOC](#table-of-contents)

## Learning Goals

By the end of this module you will be able to:

- Explain how rootless networking differs from rootful networking and why it matters.
- Publish container ports to the host and verify them.
- Create, inspect, and remove user-defined networks.
- Connect containers to multiple networks simultaneously.
- Use container DNS names for reliable inter-container service discovery.
- Choose the right network driver (bridge, host, none, macvlan) for a given scenario.
- Configure network-level security: isolate backends, expose only what you need.
- Troubleshoot DNS, port, routing, and firewall problems methodically.
- Connect containers across pods and across user-defined networks.
- Understand how networking interacts with Quadlet (systemd) deployments.


[↑ Back to TOC](#table-of-contents)

## Minimum Path (If You Are Short on Time)

If you only do a small slice of this module, do these:

- Publish a port and verify with `podman port` (Section 3).
- Create a user-defined network and verify DNS name resolution (Sections 4-5).
- Practice the multi-network isolation pattern (Section 6).
- Run the troubleshooting checklist once (Section 13).

---


[↑ Back to TOC](#table-of-contents)

## 1 How Container Networking Works (Mental Model)

Before running commands, build the mental model. Every container gets **a network namespace**: an isolated network stack with its own interfaces, routes, and firewall rules. How that namespace connects to anything else depends on the network mode. A rootless user meets three of them:

| How you start the container | Network mode | Interface inside | Address | Name resolution between containers |
|---|---|---|---|---|
| `podman run` with no `--network` | `pasta` (the rootless default) | A tap device with the same name as the host's main interface | A copy of the host's address, e.g. `192.168.1.20/24` | None. Containers cannot reach each other except through ports published on the host |
| `podman run --network podman` | The built-in `podman` bridge | `eth0` (veth) | `10.88.0.0/16` | None. DNS is disabled on this network, but containers reach each other by IP |
| `podman run --network appnet` | A user-defined bridge | `eth0` (veth) | `10.89.x.0/24` | Yes, by container name and alias (aardvark-dns) |

When two containers are on the **same user-defined network**, the bridge lets them talk to each other by IP, and Podman's DNS resolver makes them reachable **by name**. Neither the `pasta` default nor the `podman` bridge gives you name-based discovery. That is deliberate: it pushes you to create explicit named networks.

```mermaid
flowchart TD
    subgraph "Rootless network namespace"
        subgraph "User-Defined Network (appnet)"
            A["Container A<br/>10.89.1.2"] <-->|"bridge + DNS"| B["Container B<br/>10.89.1.3"]
        end
        subgraph "Built-in network (podman)"
            C["Container C<br/>10.88.0.2"] ---|"IP only — no DNS"| D["Container D<br/>10.88.0.3"]
        end
        BR1["netavark bridge<br/>podman1"]
        BR2["netavark bridge<br/>podman0"]
    end
    A --> BR1
    B --> BR1
    C --> BR2
    D --> BR2
    E["Container E<br/>no --network<br/>own namespace, host address copy"] -->|"pasta"| I
    BR1 -->|"NAT / pasta"| I["Internet"]
    BR2 -->|"NAT / pasta"| I
```

### 1.1 The Four Network Drivers

| Driver | What it does | When to use it |
|--------|-------------|----------------|
| `bridge` | Virtual L2 bridge; default for user-defined networks and the built-in `podman` network | Almost everything with more than one container |
| `host` | Container joins the host network namespace | Low-level tools. Rootless can use it; ports below 1024 still fail without extra config |
| `none` | No network interface except loopback | Batch jobs, maximum isolation |
| `macvlan` | Container appears as a separate MAC on your LAN | IoT, legacy apps that need a real LAN address |

Besides the drivers, `--network` takes modes that are not networks you create: `pasta` (the rootless default, one private stack per container), `container:<name>` (share another container's namespace), and `ns:<path>`.

> **Rootless note:** `--network=host` does join the host network namespace, including for a rootless user. The container process still cannot bind ports below 1024 unless you lower `net.ipv4.ip_unprivileged_port_start` or grant `CAP_NET_BIND_SERVICE`. `macvlan` requires root on most kernels. Stick to `bridge` unless you have a specific reason.

The bridges in the diagram live in the **rootless network namespace**, not in the host's network namespace. Podman creates that namespace the first time a rootless container joins a bridge network. `ip link` on the host does not show them. Section 7.6 has the command that does.

---


[↑ Back to TOC](#table-of-contents)

## 2 Rootless Networking In Depth

### 2.1 User-Mode Networking Helpers

Rootless Podman cannot create real network devices on the host, so a user-mode helper carries packets between container namespaces and the host. Two pictures apply. Do not mix them.

**Picture 1: no `--network` (the rootless default).** Each container gets its own network namespace. pasta creates a tap device in it, copies the host's interface name, address and routes onto it, and forwards traffic through a user process on the host. There is no bridge and no DNS between containers. Published ports (`-p`) are bound by pasta itself.

**Picture 2: bridge networks** (`--network podman` or a user-defined network, which is what the multi-container labs use). Podman creates one shared **rootless network namespace**. Inside it, netavark builds Linux bridges (`podman0` for `podman`, `podman1` and up for user-defined networks), aardvark-dns answers names, and nftables rules do NAT. pasta connects that namespace to the host. Published ports go through **rootlessport**, a small user-space proxy, by default.

```mermaid
flowchart LR
    subgraph "Picture 1: no --network"
        C1["Container netns<br/>tap: host address copy"]
    end
    subgraph "Picture 2: bridge networks"
        subgraph "Rootless network namespace"
            C2["Container eth0<br/>10.89.0.x"]
            BR["netavark bridge podman1<br/>aardvark-dns, nftables NAT"]
        end
        RP["rootlessport<br/>(published ports)"]
    end
    subgraph "Host network namespace"
        P["pasta"]
        H["Host interface"]
    end
    C1 --> P
    C2 --> BR
    BR --> P
    RP -->|"-p host port"| C2
    P --> H
```

| Helper | Role |
|---|---|
| **pasta** | The only rootless network helper in Podman 6 (`default_rootless_network_cmd`). Default since Podman 5. |
| **rootlessport** | Default forwarder for ports published on rootless bridge networks (`rootless_port_forwarder`). |
| **netavark** | The only network backend in Podman 6. Creates bridges, NAT and firewall rules. |
| **aardvark-dns** | DNS server for bridge networks with `dns_enabled: true`. |

> **Changed in Podman 6:** slirp4netns and the `--network-cmd-path` option are removed, and so is the CNI network backend. netavark uses nftables only (no iptables). See [Appendix 95](95-podman-6-changes.md).

Check what your host uses:

```bash
podman info --format '{{.Host.NetworkBackend}}'         # netavark
podman info --format '{{.Host.RootlessNetworkCmd}}'     # pasta
podman info --format '{{.Host.RootlessPortForwarder}}'  # rootlessport
```

> **Podman 5.x:** The first two commands work. `NetworkBackend` can also be `cni`, and `RootlessNetworkCmd` can be `slirp4netns` if `containers.conf` selects it. The `RootlessPortForwarder` field does not exist, so that template fails; Podman 5.x always uses rootlessport for bridge networks. `podman info` also shows `Slirp4NetnsOptions`, which Podman 6 dropped.

There is no helper left to switch in Podman 6: `default_rootless_network_cmd` accepts only `pasta`. To change a network setting for your user, add a drop-in file instead of writing a full `~/.config/containers/containers.conf`. When a user file exists it is the only main file Podman reads, so it hides every system setting; a drop-in only adds to them.

```bash
mkdir -p ~/.config/containers/containers.conf.d
cat > ~/.config/containers/containers.conf.d/50-network.conf <<'EOF'
[network]
# Experimental in Podman 6: forward published ports with pasta so the
# container sees the client's real source IP. Change it only while no
# rootless containers are running.
#rootless_port_forwarder = "pasta"
EOF
```

> **Podman 5.x:** `default_rootless_network_cmd` also accepts `slirp4netns`. Podman 5.x merges the `/usr/share`, `/etc` and `~/.config` `containers.conf` files key by key, so a small user file is safe there.

### 2.2 What Rootless Networking Cannot Do (by default)

- Bind ports < 1024 without extra OS configuration. On this platform `net.ipv4.ip_unprivileged_port_start` is typically 1024, and `/usr/bin/pasta` has no file capabilities, so those binds fail until you lower the sysctl or add `CAP_NET_BIND_SERVICE`.
- Create `macvlan` / `ipvlan` adapters (kernel requires `CAP_NET_ADMIN`).
- Skip user-mode forwarding. `--network=host` joins the host network namespace. The limit that remains is privileged ports, not "the interfaces are invisible."

### 2.3 Allowing Privileged Ports for Rootless (When Needed)

Option A — lower the unprivileged port minimum (system-wide, only if you own the machine):

```bash
sudo sysctl -w net.ipv4.ip_unprivileged_port_start=80  # allow low ports for rootless (system-wide)
# make permanent
echo "net.ipv4.ip_unprivileged_port_start=80" | sudo tee /etc/sysctl.d/99-lowport.conf  # persist across reboots
sudo sysctl -p /etc/sysctl.d/99-lowport.conf  # apply the persistent config
```

Option B — use a high port and put a reverse proxy (nginx, Caddy) in front. Strongly preferred in production.

Prefer a high port. This course does not use systemd socket activation for published ports.

---


[↑ Back to TOC](#table-of-contents)

## 3 Port Publishing

### 3.1 Basic Port Mapping

Syntax: `-p [<host-address>:]<host-port>:<container-port>`

```bash
podman run -d --name web1 -p 127.0.0.1:10120:80 docker.io/library/nginx:stable  # loopback only
curl -sS http://127.0.0.1:10120/ | head  # verify HTTP endpoint
```

Who listens on the host port depends on the network (Section 2.1). For a container without `--network`, pasta binds it. For a container on a bridge network, rootlessport binds it. `ss -ltnp` on the host shows which process holds the port.

### 3.2 Bind to a Specific Host Address

Without an address, `-p 10121:80` listens on all host interfaces (`0.0.0.0`), so other machines on your network can reach it:

```bash
podman run -d --name web-all -p 10121:80 docker.io/library/nginx:stable  # all interfaces: reachable from the LAN
```

The course binds lab ports to `127.0.0.1` unless a step needs another machine to connect.

To listen on a specific network interface IP, use an address this host actually has (`ip -4 -br addr`). Pasta refuses an address that is not on the host.

```bash
podman run -d --name web-iface -p <host-address>:10122:80 docker.io/library/nginx:stable  # replace <host-address>
```

This is important for security: a backend service should never be published to `0.0.0.0` when it only needs to be reachable by a local proxy.

### 3.3 Multiple Port Mappings

```bash
podman run -d --name multi -p 127.0.0.1:10123:80 -p 127.0.0.1:10128:443 docker.io/library/nginx:stable  # two ports
```

### 3.4 UDP Port Mapping

```bash
podman run -d --name dns-demo -p 127.0.0.1:10124:53/udp -p 127.0.0.1:10124:53/tcp docker.io/library/alpine:latest sleep 600  # same port, both protocols
```

### 3.5 Random Host Port (Ephemeral)

```bash
podman run -d --name rand-port -p 127.0.0.1::80 docker.io/library/nginx:stable  # empty host port: Podman picks one
podman port rand-port          # see what port was assigned
```

The assigned port comes from the kernel's ephemeral range (usually 32768-60999). It falls outside the course port range 10120-10128, which is fine for a throwaway test.

### 3.6 Inspect Published Ports

```bash
# Quick view
podman port web1  # show published ports

# Full JSON (useful in scripts)
podman inspect web1 --format '{{json .NetworkSettings.Ports}}'  # inspect container/image metadata

# Everything in one JSON dump
podman inspect web1 | python3 -m json.tool | grep -A10 '"Ports"'  # inspect container/image metadata
```

Cleanup:

```bash
podman rm -f web1 web-all web-iface multi rand-port dns-demo  # cleanup containers (-f ignores names you did not create)
```

---


[↑ Back to TOC](#table-of-contents)

## 4 The Default Network vs User-Defined Networks

### 4.1 Why the Default Network Is Not Enough

When you run `podman run` without `--network` as a rootless user, the container does **not** join a bridge. It gets its own pasta network stack (Section 2.1). That isolates it well, but it cannot talk to other containers except through ports published on the host.

> **Podman 5.x:** Same as Podman 6. Rootful Podman, on any version, puts a container without `--network` on the `podman` bridge instead.

The built-in `podman` bridge (`--network podman`, and the rootful default) has other problems:

1. **No automatic DNS.** Containers cannot find each other by name.
2. **Shared blast radius.** Every container on that bridge can reach every other one at the IP level.
3. **No grouping.** A compromised container can attempt connections to any other container on the same bridge, whichever application it belongs to.

User-defined networks fix all three: DNS by name, and one network per application or tier.

### 4.2 Creating a User-Defined Network

```bash
podman network create appnet  # create a network
```

List networks:

```bash
podman network ls  # list networks
```

Expected output: your new `appnet` and the built-in `podman` network.

Inspect the network (shows subnet, gateway, driver):

```bash
podman network inspect appnet  # inspect a network
```

Key fields to understand:

```
"driver": "bridge"
"subnets": [{ "subnet": "10.89.x.0/24", "gateway": "10.89.x.1" }]
"dns_enabled": true
```

Notice `dns_enabled: true` — this is the key difference from the default network.

### 4.3 Custom Subnet and Gateway

```bash
podman network create --subnet 172.28.0.0/24 --gateway 172.28.0.1 myapp-net  # create a network
```

Use custom subnets when:
- You need deterministic IPs (rare; prefer DNS names instead).
- You need to avoid subnet collisions with your VPN or office network.

### 4.4 Internal Networks (No External Access)

An internal network has no route to the outside world. Containers on it cannot reach the internet.

```bash
podman network create --internal db-internal  # create a network
```

Use this for databases, caches, and any service that has no business reaching the internet.

Verify:

```bash
podman run --rm --network db-internal docker.io/library/alpine:latest sh -lc 'wget -qO- --timeout=3 http://example.com || echo BLOCKED'  # run a container
```

Expected: connection times out or is refused. That is the intended behavior.

```bash
podman network rm db-internal  # remove the internal demo network
podman network rm myapp-net    # remove the custom-subnet demo network
```

### 4.5 Remove a Network

Keep `appnet` for now: Section 7 inspects it and removes it at the end. These are the commands:

```bash
podman network rm appnet  # fails if any container (running or stopped) still uses it
```

If containers are still attached, find them, then remove the network together with them:

```bash
podman ps -a --filter network=appnet  # list attached containers
podman network rm -f appnet           # -f also removes those containers
```

Podman 6.1 adds `--ignore` (`-i`): `podman network rm -i appnet` succeeds even when the network is already gone, which is useful in cleanup scripts.

> **Podman 5.x:** There is no `--ignore`. Use `podman network exists appnet && podman network rm appnet`.

### 4.6 Bridge Networks Are Isolated From Each Other

Containers on **different** bridge networks cannot talk to each other, even by IP address. netavark adds nftables rules that drop traffic between bridges.

> **Changed in Podman 6:** Bridge networks default to `isolate=strict` (netavark 2). On Podman 5.x two containers on different user-defined networks could reach each other by IP (only DNS kept them apart). See [Appendix 95](95-podman-6-changes.md).

Prove it:

```bash
podman network create net-a
podman network create net-b
podman run -d --name iso-target --network net-a docker.io/library/alpine:latest \
  sh -c 'while true; do echo hi | nc -l -p 8080; done'
IP=$(podman inspect iso-target --format '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}')
podman run --rm --network net-b docker.io/library/alpine:latest \
  sh -c "nc -w 2 $IP 8080 && echo REACHED || echo BLOCKED"   # expected on Podman 6: BLOCKED
podman rm -f -t 0 iso-target
podman network rm net-a net-b
```

The `isolate` option on `podman network create` controls this:

| Value | Effect |
|---|---|
| `strict` (default) | Block traffic to and from every other bridge network |
| `true` | Block traffic only to other networks that also have isolation on |
| `false` | No isolation: the Podman 5.x behaviour |

Use `podman network create --opt isolate=false <name>` on **both** networks only if two networks really must exchange traffic. The better fix is usually to attach the one container that needs both sides to both networks (Section 6).

> **Podman 5.x:** The test above prints `hi` and `REACHED`. Create the networks with `--opt isolate=true` to get isolation there.

---


[↑ Back to TOC](#table-of-contents)

## 5 Container DNS and Service Discovery

### 5.1 How It Works

Podman runs an embedded DNS resolver (backed by **aardvark-dns** on modern versions). When `dns_enabled: true` on a network:

- Every container on that network is registered with its **container name** and any **network aliases**.
- DNS queries inside containers are answered by the Podman DNS resolver.
- The resolver is reachable at the network gateway address (usually the first usable IP on the subnet).

### 5.2 Basic DNS Lab

```bash
podman network create testdns  # create a network

# Start a named container
podman run -d --name server-a --network testdns docker.io/library/alpine:latest sleep 600  # run a container

# From another container, resolve the name
podman run --rm --network testdns docker.io/library/alpine:latest sh -lc 'getent hosts server-a'  # run a container
```

Expected output: an IP address followed by `server-a`.

Test TCP connectivity:

```bash
podman run --rm --network testdns docker.io/library/alpine:latest sh -lc 'nc -w 1 server-a 80 || echo "port not open (expected)"'  # BusyBox nc has no -z

podman rm -f server-a
podman network rm testdns
```

### 5.3 Network Aliases

An alias lets you give a container an **additional DNS name** on a specific network. This is useful for:

- Running multiple containers that all answer as `db` (blue/green rotation).
- Giving a container a short service name regardless of its actual container name.

```bash
podman network create alias-demo  # create a network

podman run -d --name primary-db --network alias-demo --network-alias db docker.io/library/alpine:latest sleep 600  # run a container

# Resolve by alias
podman run --rm --network alias-demo docker.io/library/alpine:latest sh -lc 'getent hosts db'  # run a container

podman rm -f primary-db
podman network rm alias-demo
```

Both the container name (`primary-db`) and the alias (`db`) resolve to the same IP.

### 5.4 Multiple Containers Sharing an Alias (Load-Balancing Pattern)

When multiple containers share the same alias on a network, DNS returns **all IPs** (round-robin).

```bash
podman network create lb-demo  # create a network

podman run -d --name app-1 --network lb-demo --network-alias app docker.io/library/alpine:latest sleep 600  # run a container
podman run -d --name app-2 --network lb-demo --network-alias app docker.io/library/alpine:latest sleep 600  # run a container

# Resolve - you may see both IPs
podman run --rm --network lb-demo docker.io/library/alpine:latest sh -lc 'for i in 1 2 3 4; do getent hosts app; done'  # run a container

# Cleanup
podman rm -f app-1 app-2  # cleanup containers
podman network rm lb-demo # remove the network
```

> This is primitive load balancing. For production you want a real load balancer in front. But the DNS pattern is real.

### 5.5 Custom DNS Servers

Override the DNS server used inside a container (useful on corporate networks or when using a split-horizon DNS):

```bash
podman run --rm --dns 1.1.1.1 docker.io/library/alpine:latest sh -lc 'cat /etc/resolv.conf'  # run a container
```

Add DNS search domains:

```bash
podman run --rm --dns-search corp.example.com docker.io/library/alpine:latest sh -lc 'cat /etc/resolv.conf'  # run a container
```

Set a custom `/etc/hosts` entry:

```bash
podman run --rm --add-host myservice:10.0.1.50 docker.io/library/alpine:latest sh -lc 'getent hosts myservice'  # run a container
```

---


[↑ Back to TOC](#table-of-contents)

## 6 Connecting Containers to Multiple Networks

A container can be a member of more than one network simultaneously. This is the correct way to build a tiered architecture:

```mermaid
flowchart LR
    I["internet"] --> F["frontend-net"] --> A["app"] --> B["backend-net"] --> D["db"]
```

- `app` is on both `frontend-net` and `backend-net`.
- `db` is only on `backend-net`.
- `frontend` is only on `frontend-net`.

```mermaid
flowchart LR
    I["Internet"] -->|"port 10120"| FE["frontend<br/>(nginx proxy)<br/>frontend-net only"]
    subgraph "frontend-net"
        FE
        APP["app<br/>(API server)<br/>both networks"]
    end
    subgraph "backend-net (--internal)"
        APP
        DB["db<br/>(database)<br/>backend-net only"]
    end
    FE -->|"HTTP → api alias"| APP
    APP -->|"SQL → db name"| DB
    DB -. "NO outbound" .-> I
```

### 6.1 Multi-Network Example

```bash
podman network create frontend-net  # create a network
podman network create --internal backend-net  # internal: no route out, matching the diagram

# DB: only on backend
podman run -d --name db --network backend-net docker.io/library/alpine:latest sleep 600  # run a container

# App: on both networks
podman run -d --name app --network frontend-net docker.io/library/alpine:latest sleep 600  # run a container

# Connect app to backend AFTER it is running
podman network connect backend-net app  # attach a container to a network

# Frontend: only on frontend
podman run -d --name frontend --network frontend-net docker.io/library/alpine:latest sleep 600  # run a container

# Verify: frontend can reach app
podman exec frontend sh -lc 'getent hosts app'  # run a command in a running container

# Verify: frontend CANNOT resolve db (different network, so a different DNS scope)
podman exec frontend sh -lc 'getent hosts db || echo "NOT REACHABLE"'  # run a command in a running container

# Verify: frontend CANNOT reach db by IP either (bridge isolation, Section 4.6)
DBIP=$(podman inspect db --format '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}')
podman exec frontend sh -lc "ping -c1 -W2 $DBIP >/dev/null && echo REACHED || echo BLOCKED"  # Podman 6: BLOCKED

# Verify: app CAN reach db
podman exec app sh -lc 'getent hosts db'  # run a command in a running container
```

`app` reaches `db` even with strict isolation, because `app` has an interface on `backend-net` itself. Isolation only blocks traffic that would cross from one bridge to another.

### 6.2 Disconnect from a Network Without Stopping

Do this while `app` and `backend-net` from section 6.1 are still running.

```bash
podman network disconnect backend-net app  # detach a container from a network
```

Verify the container no longer has the interface:

```bash
podman exec app ip addr  # BusyBox ip: only lo and eth0 (frontend-net) remain
```

Reconnect:

```bash
podman network connect backend-net app  # attach a container to a network
```

Cleanup from section 6.1:

```bash
podman rm -f db app frontend               # stop and remove containers
podman network rm frontend-net backend-net # remove networks
```

---


[↑ Back to TOC](#table-of-contents)

## 7 Inspecting Network State

This section uses `appnet` from Section 4.2 and one container on it. If you removed `appnet`, create it again first with `podman network create appnet`.

```bash
podman run -d --name inspect-demo --network appnet docker.io/library/alpine:latest sleep 600  # something to inspect
```

### 7.1 List All Networks

```bash
podman network ls  # list networks
```

### 7.2 Detailed Network Info

```bash
podman network inspect appnet  # inspect a network
```

Shows: driver, subnets, gateways, connected containers, DNS state.

### 7.3 Which Network Is a Container On?

```bash
podman inspect <name> --format '{{json .NetworkSettings.Networks}}'  # inspect container/image metadata
```

Or see all networks and their connected containers:

```bash
podman network inspect appnet --format '{{json .Containers}}'  # inspect a network
```

### 7.4 Show Container IP Address

```bash
podman inspect <name> --format '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}'  # inspect container/image metadata
```

For multi-network containers:

```bash
podman inspect <name> --format '{{range $name, $net := .NetworkSettings.Networks}}{{$name}}: {{$net.IPAddress}}{{"\n"}}{{end}}'  # one line per network
```

Try both with `inspect-demo` as `<name>`. A container started without `--network` prints nothing here: pasta mode has no entry under `.NetworkSettings.Networks`.

### 7.5 View Interfaces Inside a Running Container

Alpine has BusyBox `ip`. The official nginx image has no `ip` at all; read `/proc/net/dev` there.

```bash
podman exec inspect-demo ip addr         # BusyBox ip in Alpine
podman exec inspect-demo ip route        # default route via the network gateway
podman exec <name> cat /proc/net/dev     # interfaces, for images without ip
podman exec <name> cat /etc/resolv.conf  # DNS server: the network's gateway address
```

### 7.6 Host-Side View

Rootless bridges are not in the host network namespace. `ip link` on the host shows nothing for them. Look inside the rootless netns:

```bash
podman unshare --rootless-netns ip link show type bridge  # podman0 and user-defined bridges
podman unshare --rootless-netns nft list ruleset          # netavark's NAT and isolation rules (table inet netavark)
```

The rootless netns exists only while at least one container is on a bridge network; with none running, these commands show nothing.

> **Changed in Podman 6:** netavark writes nftables rules only. iptables support is gone, so `iptables -L` shows nothing useful. The `firewall_driver` setting in `containers.conf` accepts `nftables`, `none` or `firewalld` (experimental). See [Appendix 95](95-podman-6-changes.md).

Cleanup for this section:

```bash
podman rm -f -t 0 inspect-demo
podman network rm appnet
```

---


[↑ Back to TOC](#table-of-contents)

## 8 Network Drivers — Deeper Look

### 8.1 Bridge (Default)

```bash
podman network create --driver bridge mybridge  # create a network
```

Characteristics:
- Creates a Linux bridge in the rootless network namespace (netavark's default bridge is `podman0`). It is not visible to `ip link` in the host netns.
- Uses NAT (masquerade, nftables) for outbound traffic, with pasta carrying packets to the host.
- Containers get private IPs (`10.89.x.0/24` for user-defined networks, `10.88.0.0/16` for `podman`). The host cannot route onto that bridge; it reaches published ports through the port forwarder.
- Is isolated from every other bridge network by default (`isolate=strict`, Section 4.6).

**Port forwarding on rootless bridge networks** is set by `rootless_port_forwarder` in `containers.conf`:

| Value | How it works | Client source IP inside the container |
|---|---|---|
| `rootlessport` (default) | A user-space proxy process accepts the connection on the host and opens a new one into the container | Lost: the container sees an address from the rootless network, not the client's |
| `pasta` (experimental, Podman 6) | pasta adds forwarding rules and splices the traffic | Preserved |

Containers started **without** `--network` are different: pasta binds their published ports directly and passes connections from other machines in with the client's source address.

> **Podman 5.x:** There is no `rootless_port_forwarder` setting. Bridge networks always use rootlessport.

### 8.2 None (No Networking)

```bash
podman run --rm --network none docker.io/library/alpine:latest ip addr  # BusyBox ip
```

Only `lo` (loopback) is present. Useful for:
- Batch jobs that need complete network isolation.
- Security-sensitive workloads that must never dial out.

### 8.3 Host

```bash
podman run --rm --network host docker.io/library/alpine:latest ip addr  # joins the host netns
```

The container sees the host's network interfaces. There is no NAT and no port mapping. Rootless processes still cannot bind ports below 1024. Avoid `--network=host` for production services in this course.

> **Changed in Podman 6:** With `--network host`, the name `host.containers.internal` resolves to `127.0.0.1`, because the container already shares the host's loopback. See [Appendix 95](95-podman-6-changes.md).

### 8.4 macvlan (Requires Root or Capabilities)

```bash
# rootful or with NET_ADMIN capability only
podman network create --driver macvlan --opt parent=eth0 --subnet 192.168.1.0/24 --gateway 192.168.1.1 macvlan-net  # create a network
```

The container appears as a distinct host on your physical LAN. Useful for legacy protocols (DHCP from upstream, mDNS, etc.).

---


[↑ Back to TOC](#table-of-contents)

## 9 Network Security Patterns

### 9.1 The Principle: Expose Nothing You Don't Need To

Every port you publish is an attack surface. Every network link you create is a potential pivot point.

Default stance:

- **Databases** → no port published, internal network only.
- **Caches** → no port published, internal network only.
- **APIs** → port published to loopback or internal network, reverse proxy in front.
- **Reverse proxy** → the only container with a public port.

```mermaid
flowchart TD
    USER["External User"] -->|"TCP 80/443"| PROXY["Reverse Proxy<br/>public-tier only<br/>port 80:80 published"]
    subgraph "public-tier"
        PROXY
    end
    PROXY -->|"HTTP → api"| API["API Server<br/>app-tier only<br/>no published port"]
    subgraph "app-tier"
        API
    end
    API -->|"SQL → db"| DB["Database<br/>data-tier (--internal)<br/>no published port"]
    subgraph "data-tier (--internal)"
        DB
        CACHE["Cache<br/>data-tier (--internal)<br/>no published port"]
    end
    API -->|"Redis → cache"| CACHE
    DB -. "blocked" .-> INET["Internet"]
    CACHE -. "blocked" .-> INET
```

### 9.2 Segment Networks by Trust Zone

```mermaid
flowchart LR
    subgraph PUB["public-net"]
        PX["proxy"]
    end
    subgraph APPN["app-net"]
        PX2["proxy"]
        AP["app"]
    end
    subgraph DBN["db-net"]
        AP2["app"]
        DBX["db"]
    end
```

| Network | Members |
|---|---|
| `public-net` | web / proxy containers only |
| `app-net` | app containers + proxy |
| `db-net` | db containers + app |

The DB is never on `public-net`. The proxy is never on `db-net`. A container listed in two networks has an interface on each; because bridges are isolated (Section 4.6), that container is the only path between them.

### 9.3 Combine with `--internal` Flag

```bash
podman network create --internal private-db  # create a network
umask 077
read -rs PASSWORD
printf '%s' "$PASSWORD" > ./pgpass.txt
unset PASSWORD
podman secret create pg_password ./pgpass.txt
rm -f ./pgpass.txt
podman run -d --name postgres --network private-db \
  --secret pg_password \
  -e POSTGRES_PASSWORD_FILE=/run/secrets/pg_password \
  docker.io/library/postgres:16-alpine  # password from a file, not -e POSTGRES_PASSWORD
```

This DB can never initiate outbound connections. It cannot call home, exfiltrate data to an external server, or participate in an outbound botnet.

```bash
podman rm -f postgres
podman network rm private-db
podman secret rm pg_password
```

### 9.4 Use `--network-alias` for Service Contracts

Name your services after their role, not their implementation:

```bash
--network-alias db         # not "postgres-16-container-prod"
--network-alias cache      # not "redis-7.2"
--network-alias api        # not "my-app-v3"
```

When you upgrade a service, you swap the container and preserve the alias. Nothing else needs to change.

### 9.5 Avoid Publishing to 0.0.0.0 Unnecessarily

```bash
# Bad for an internal API
-p 10120:8080              # listens on all interfaces

# Better
-p 127.0.0.1:10120:8080   # loopback only
```

---


[↑ Back to TOC](#table-of-contents)

## 10 Full Lab: Three-Tier Isolated Stack

Build a realistic, isolated three-tier stack:

- **reverse proxy** (nginx): published to host on 10120, on `frontend-net`
- **app** (alpine with netcat): on `frontend-net` and `app-net`
- **db** (alpine simulating a database): on `app-net` only, no published port

### Step 1 — Create Networks

```bash
podman network create frontend-net  # create a network
podman network create --internal app-net  # create a network
```

### Step 2 — Start the "DB"

```bash
podman run -d --name db --network app-net docker.io/library/alpine:latest sh -lc 'while true; do echo "DB OK" | nc -l -p 5432; done'  # run a container
```

### Step 3 — Start the "App"

```bash
podman run -d --name app --network app-net docker.io/library/alpine:latest sleep 600  # run a container
```

Connect app to the frontend network as well, with the alias `api` on that network:

```bash
podman network connect --alias api frontend-net app  # attach with a DNS alias on frontend-net
```

An alias belongs to one network. `--network-alias` on `podman run` applies only to the networks given at run time; it is not copied to a network you add later with `podman network connect`. Pass `--alias` to `connect` instead.

### Step 4 — Start the Reverse Proxy

```bash
podman run -d --name proxy --network frontend-net -p 127.0.0.1:10120:80 docker.io/library/nginx:stable  # run a container
```

### Step 5 — Verify Connectivity

App can reach DB:

```bash
podman exec app sh -lc 'getent hosts db && echo DNS OK'  # run a command in a running container
```

Proxy can reach app:

```bash
podman exec proxy sh -lc 'getent hosts api && echo DNS OK'  # run a command in a running container
```

Proxy CANNOT reach DB (different network, so no DNS entry, and strict bridge isolation also blocks the IP):

```bash
podman exec proxy sh -lc 'getent hosts db 2>&1 || echo "ISOLATED: expected"'  # run a command in a running container
```

DB CANNOT reach the internet (internal network):

```bash
podman exec db sh -lc 'wget -qO- --timeout=3 http://example.com 2>&1 || echo "BLOCKED: expected"'  # run a command in a running container
```

Host can reach proxy via published port:

```bash
curl -sSI http://127.0.0.1:10120/  # verify HTTP endpoint
```

### Step 6 — Cleanup

```bash
podman rm -f db app proxy              # stop and remove containers
podman network rm frontend-net app-net # remove networks
```

---


[↑ Back to TOC](#table-of-contents)

## 11 Connecting Containers to Pods on a Network

Pods (covered in Module 7) and user-defined networks interact naturally. You can place an entire pod on a named network:

```bash
podman network create podnet  # create a network

podman pod create --name mypod --network podnet -p 127.0.0.1:10127:80  # create a pod

podman run -d --pod mypod --name pod-nginx docker.io/library/nginx:stable  # run a container

# A container outside the pod resolves the pod by its infra container's IP
# or by any container name inside:
podman run --rm --network podnet docker.io/library/alpine:latest sh -lc 'getent hosts pod-nginx'  # run a container

podman pod rm -f mypod  # stop and remove the pod and its containers
podman network rm podnet  # remove the network
```

---


[↑ Back to TOC](#table-of-contents)

## 12 Networking in Quadlet (systemd) Deployments

Quadlet `.network` unit files let you declare Podman networks as systemd-managed resources. This ensures networks exist before containers start.

### 12.1 Declare a Network Unit

Create `~/.config/containers/systemd/appnet.network`:

```ini
[Unit]
Description=Application private network

[Network]
Driver=bridge
Internal=true
```

### 12.2 Reference the Network in a Container Unit

In your `.container` unit file:

```ini
[Container]
Image=docker.io/library/nginx:stable
Network=appnet.network
```

Quadlet generates `appnet-network.service`, which creates the network before your container starts, and adds the dependency for you. The Podman network it creates is called **`systemd-appnet`**, not `appnet`: Quadlet prefixes the name unless you set it. To get exactly `appnet`, add `NetworkName=` to the `[Network]` section:

```ini
[Network]
NetworkName=appnet
Driver=bridge
Internal=true
```

`podman network ls` shows the name in use. Inside the container unit, `Network=appnet.network` works in both cases.

Full Quadlet networking is covered in Module 11.

---


[↑ Back to TOC](#table-of-contents)

## 13 Troubleshooting Networking

### 13.1 Symptom: Container Cannot Reach Another Container by Name

Checklist:

1. Are both containers on the **same user-defined network**? (Not the default `podman` network.)
2. Is `dns_enabled: true` on that network?
3. Are both containers **running** (not exited)?
4. Are you using the **container name** (or an alias), not the hostname?

```mermaid
flowchart TD
    S(["DNS resolution fails"]) --> Q1{"Same user-defined<br/>network?"}
    Q1 -->|"No"| F1["Fix: podman network connect<br/>OR restart on correct network"]
    Q1 -->|"Yes"| Q2{"dns_enabled: true<br/>on network?"}
    Q2 -->|"No"| F2["Fix: recreate network<br/>(default networks have dns disabled)"]
    Q2 -->|"Yes"| Q3{"Both containers<br/>running?"}
    Q3 -->|"No"| F3["Fix: podman start <name>"]
    Q3 -->|"Yes"| Q4{"Using container name<br/>or alias?"}
    Q4 -->|"No — using hostname"| F4["Fix: use --name, not --hostname<br/>for DNS registration"]
    Q4 -->|"Yes"| F5["Run debug sidecar:<br/>podman run --rm --network <net><br/>alpine getent hosts <target>"]
```

```bash
# Check network membership
podman inspect <name> --format '{{json .NetworkSettings.Networks}}'  # inspect container/image metadata

# Verify DNS is enabled on the network
podman network inspect <net> --format '{{.DNSEnabled}}'  # inspect a network

# Try a live DNS lookup from a debug container
podman run --rm --network <net> docker.io/library/alpine:latest sh -lc 'getent hosts <target-name>'  # run a container
```

### 13.2 Symptom: Cannot Connect Even Though DNS Resolves

DNS working but TCP failing means the service is not listening, is on the wrong port, or there is a firewall rule.

```bash
# Check if the port is open. BusyBox nc has no -z.
podman run --rm --network <net> docker.io/library/alpine:latest sh -lc 'nc -w 1 <target> <port> && echo open'  # run a container

# Alpine and the official nginx image have no ss or netstat. /proc/net/tcp lists listeners.
podman exec <target> cat /proc/net/tcp
```

### 13.3 Symptom: Port Published But Cannot Reach from Host

```bash
# Confirm the port mapping
podman port <name>  # show published ports

# Confirm the process is listening inside the container.
# ss is not in Alpine or the official nginx image; /proc/net/tcp is.
podman exec <name> cat /proc/net/tcp

# Check host firewall (firewalld is the RHEL/Fedora tool) for access from other machines
sudo firewall-cmd --list-all

# Which host process holds the port: pasta (no --network) or rootlessport (bridge network)
ss -ltnp | grep ':<port>'

# Check the container's host binding
podman inspect <name> --format '{{json .NetworkSettings.Ports}}'  # inspect container/image metadata
# Look for "HostIp" - if it's 127.0.0.1, you can only reach from localhost
```

### 13.4 Symptom: `nc` or `wget` Not Available in Container

Use a debug sidecar with networking tools:

```bash
podman run --rm --network <net> docker.io/nicolaka/netshoot:latest curl -v http://<target>:<port>/  # verify HTTP endpoint
```

Or use a minimal alpine with a one-liner install:

```bash
podman run --rm --network <net> docker.io/library/alpine:latest sh -lc 'apk add -q curl && curl -v http://<target>:<port>/'  # run a container
```

### 13.5 Symptom: Container Cannot Reach the Internet

```bash
# Verify DNS
podman exec <name> sh -lc 'cat /etc/resolv.conf'  # run a command in a running container

# Try pinging a well-known IP (not DNS-dependent)
podman exec <name> ping -c3 8.8.8.8  # run a command in a running container

# Try DNS resolution
podman exec <name> sh -lc 'getent hosts example.com'  # run a command in a running container

# Check if the network is internal
podman network inspect <net> --format '{{.Internal}}'  # inspect a network
```

If the network is `internal: true`, outbound traffic is intentionally blocked.

If DNS fails but the IP works, the problem is your DNS resolver configuration.

### 13.6 Symptom: Sporadic Connection Failures (Rootless)

This is often a pasta or rootlessport limit with UDP under high load, or a port exhaustion issue.

```bash
# pasta errors show up on the container, not on the Podman API socket
podman logs <name>
journalctl --user -u <name>.service -n 50 --no-pager   # when the container is a Quadlet unit
```

`podman.socket` is the API socket. It does not log pasta failures.

### 13.7 Symptom: Two Networks Cannot Talk, Even by IP

On Podman 6 this is expected: bridge networks are isolated by default (Section 4.6). Attach the container that needs both sides to both networks with `podman network connect`, or create both networks with `--opt isolate=false`.

```bash
podman network inspect <net> --format '{{.Options}}'  # map[isolate:false] if isolation was turned off
```

### 13.8 Useful Debugging One-Liners

```bash
# All running container IPs
podman ps -q | xargs -I{} podman inspect {} --format '{{.Name}}: {{range .NetworkSettings.Networks}}{{.IPAddress}} {{end}}'  # list containers

# All networks and their subnets
podman network ls -q | xargs -I{} podman network inspect {} --format '{{.Name}}: {{range .Subnets}}{{.Subnet}}{{end}}'  # list networks

# Which containers are on a given network
podman network inspect <net> --format '{{range $id, $c := .Containers}}{{$c.Name}} {{end}}'  # inspect a network

# Container's effective DNS config
podman exec <name> cat /etc/resolv.conf  # run a command in a running container
```

---


[↑ Back to TOC](#table-of-contents)

## 14 Common Patterns Reference

These are **sketches**, not labs. `myapp:latest` is not an image in this course. The ports and image names below follow the course rules (high ports, fully qualified names, no password in the environment) so you can adapt them. Do not publish host port 80 from a rootless user.

### Pattern A — Single Shared App Network (Simple Stack)

```bash
podman network create app
podman run -d --name db    --network app docker.io/library/alpine:latest sleep infinity  # stand-in; a real Postgres needs a secret file
podman run -d --name cache --network app docker.io/library/redis:7-alpine
podman run -d --name api   --network app -p 127.0.0.1:10121:8000 myapp:latest
podman run -d --name proxy --network app -p 127.0.0.1:10120:80 docker.io/library/nginx:stable
```

### Pattern B — Segmented Networks (Recommended for Production)

```bash
podman network create --internal data-tier
podman network create app-tier
podman network create public-tier

podman run -d --name db     --network data-tier   docker.io/library/alpine:latest sleep infinity
podman run -d --name cache  --network data-tier   docker.io/library/redis:7-alpine
podman run -d --name api    --network app-tier    myapp:latest
podman network connect data-tier api              # api reaches db and cache

podman run -d --name proxy  --network public-tier -p 127.0.0.1:10120:80 docker.io/library/nginx:stable
podman network connect app-tier proxy             # proxy reaches api
```

### Pattern C — Debug Sidecar (Ephemeral)

```bash
podman run --rm -it --network <same-net> docker.io/library/alpine:latest sh  # run a container
# Now you have a shell inside the network with tools
```

### Pattern D — One-Time Migration Container

```bash
podman run --rm --network app-tier myapp:latest ./migrate.sh  # do not pass secrets with --env-file
```

---


[↑ Back to TOC](#table-of-contents)

## Checkpoint

You should be able to answer the following without looking at commands:

- What is the fundamental difference between the default `podman` network and a user-defined network?
- Where does a rootless container go when you pass no `--network`, and why can two such containers not reach each other?
- Why can two containers on different user-defined networks not reach each other by IP on Podman 6?
- Why does `--internal` improve security for a database network?
- How do containers find each other by name (what Podman feature enables this)?
- When would you use a network alias instead of a container name?
- What flag restricts a port binding to loopback only?
- How do you connect a running container to a second network without restarting it?
- What is the first tool you reach for when a container cannot be found by DNS?

---


[↑ Back to TOC](#table-of-contents)

## Quick Quiz

1. You start two containers with `podman run` and no `--network`. Container A tries to `curl http://container-b/`. It fails with "could not resolve host". What is the most likely cause and fix?

2. You start a database with `-p 5432:5432`. A security reviewer flags this as a problem. Why, and how do you fix it?

3. You have an `app` container that needs to talk to both a `frontend` network and a `backend` network. What is the cleanest way to set this up, and what command do you use to add the second network connection after the container is running?

4. Two containers share the network alias `api`. A third container queries `getent hosts api`. What does it get back? What does this enable?

5. A container can ping `8.8.8.8` but cannot resolve `example.com`. What is the most likely problem?

6. You check `podman port mycontainer` and it shows host port 10120 mapped. But `curl http://127.0.0.1:10120/` fails. Name three things to check next.

---


[↑ Back to TOC](#table-of-contents)

## Further Reading

- Podman networking documentation: `man podman-network`
- aardvark-dns project (embedded DNS): https://github.com/containers/aardvark-dns
- pasta (rootless networking helper): https://passt.top/
- netavark (network backend, bridge isolation): https://github.com/containers/netavark
- `podman-network-create(1)` (the `isolate` option): https://docs.podman.io/en/latest/markdown/podman-network-create.1.html
- `containers.conf(5)` (`rootless_port_forwarder`, `firewall_driver`): https://github.com/containers/common/blob/main/docs/containers.conf.5.md
- Podman 6 changes for this course: [Appendix 95](95-podman-6-changes.md)
- nftables and container networking: see Module 13 (Troubleshooting)


[↑ Back to TOC](#table-of-contents)

---

© 2026 UncleJS — Licensed under [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/)
