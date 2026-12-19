# Module 11: Production Baseline (systemd + Quadlet)
[![CC BY-NC-SA 4.0](https://img.shields.io/badge/License-CC%20BY--NC--SA%204.0-lightgrey)](../LICENSE.md)
[![RHEL 10](https://img.shields.io/badge/platform-RHEL%2010-red)](https://access.redhat.com/products/red-hat-enterprise-linux)
[![Podman](https://img.shields.io/badge/Podman-rootless-purple)](https://podman.io)

<a id="table-of-contents"></a>

## Table of Contents

- [Learning Goals](#learning-goals)
- [Why Quadlet](#why-quadlet)
- [Mental Model: Quadlet as a Generator](#mental-model-quadlet-as-a-generator)
- [Boot Safety (Rootless)](#boot-safety-rootless)
- [Where Quadlet Files Live](#where-quadlet-files-live)
- [Unit File Types](#unit-file-types)
- [Anatomy of a .container Unit](#anatomy-of-a-container-unit)
- [How "Enable" Works for Quadlet](#how-enable-works-for-quadlet)
- [Helpful Podman Commands](#helpful-podman-commands)
- [Installing Units: podman quadlet or cp](#installing-units-podman-quadlet-or-cp)
- [Lab: Your First Quadlet Container](#lab-your-first-quadlet-container)
- [Lab: Pre-Create a Network and Volume (Quadlet)](#lab-pre-create-a-network-and-volume-quadlet)
- [Debugging Quadlet Syntax](#debugging-quadlet-syntax)
- [Dependencies Between Quadlets](#dependencies-between-quadlets)
- [Upgrades and Rollback](#upgrades-and-rollback)
- [Restart Policies](#restart-policies)
- [Secrets](#secrets)
- [Checkpoint](#checkpoint)
- [Quick Quiz](#quick-quiz)
- [Further Reading](#further-reading)

Quadlet lets you define containers, pods, networks, and volumes as declarative unit files that systemd manages.


[↑ Back to TOC](#table-of-contents)

## Learning Goals

- Explain what Quadlet is and how it differs from `podman run` + a shell script.
- Manage containers with systemd user services.
- Use Quadlet `.container`, `.pod`, `.network`, and `.volume` units, and know what `.image`, `.build`, `.kube` and `.artifact` units do.
- Install, list, print and remove units with `podman quadlet`.
- Make services reboot-safe with predictable restarts.
- Debug generator failures quickly.
- Wire up dependencies so containers start in the right order.


[↑ Back to TOC](#table-of-contents)

## Why Quadlet

Before Quadlet, the common approach was `podman generate systemd` — which produced a fragile, auto-generated unit file that embedded the full `podman run` command. It was hard to maintain and broke on container name changes.

`podman generate systemd` still exists in Podman 6.1, but its man page and help are marked `[DEPRECATED]` and it gets no new features. Do not start new work with it. Write Quadlet units instead.

Quadlet is a **systemd generator** built into Podman. You write a small, human-readable `.container` file. Quadlet translates it to a `.service` unit at daemon-reload time. Advantages:

| Approach | Maintainability | Restart safety | systemd integration |
|---|---|---|---|
| Shell script | Low | None | None |
| `podman generate systemd` | Low (auto-generated) | ✅ | Partial |
| Quadlet | ✅ High | ✅ | ✅ Full |
| Kubernetes | Very high but heavy | ✅ | ❌ Not systemd |

Quadlet gives you:
- **Restart policies** — `on-failure`, `always`, etc.
- **Boot integration** — services survive reboots automatically.
- **Dependency ordering** — `After=` / `Requires=` between units.
- **journald logs** — all container output routed to `journalctl`.
- **No docker-compose dependency** — pure systemd + Podman.


[↑ Back to TOC](#table-of-contents)

## Mental Model: Quadlet as a Generator

```mermaid
sequenceDiagram
    participant You
    participant Quadlet as "Quadlet generator<br/>(podman-user-generator)"
    participant systemd
    participant Podman

    You->>You: podman quadlet install hello-nginx.container<br/>(copies it to ~/.config/containers/systemd/)
    You->>systemd: daemon-reload (podman quadlet install does it for you)
    systemd->>Quadlet: Run generator (reads .container files)
    Quadlet->>systemd: Emit hello-nginx.service (generated unit)
    You->>systemd: systemctl --user start hello-nginx.service
    systemd->>Podman: ExecStart=podman run ... (generated command)
    Podman->>systemd: Container running (PID tracked)
    Note over systemd,Podman: Restart, logs, stop all via systemd
```

The key insight: **you write declarative config; Quadlet writes the systemd unit; systemd manages the container lifecycle**. You never maintain the generated `.service` file directly.


[↑ Back to TOC](#table-of-contents)

## Boot Safety (Rootless)

By default, user systemd sessions only start when a user logs in. For a server where you want services to start at boot (before login), enable **lingering**:

```bash
sudo loginctl enable-linger "$USER"  # allow user services to start at boot
```

Check linger status:

```bash
loginctl show-user "$USER" | grep Linger  # Linger=yes means boot-safe
```

Without linger, your Quadlet services will not start until you log in — which defeats the purpose of a server.


[↑ Back to TOC](#table-of-contents)

## Where Quadlet Files Live

The rootless (user) generator reads these directories, from `podman-systemd.unit(5)`:

| Path | Who writes it | Notes |
|---|---|---|
| `$XDG_RUNTIME_DIR/containers/systemd/` | You | Temporary: under `/run/user/<UID>`, gone at logout or reboot. Good for tests |
| `~/.config/containers/systemd/` (`$XDG_CONFIG_HOME/containers/systemd/`) | You, or `podman quadlet install` | **Use this in the course** |
| `/etc/containers/systemd/users/$UID/` | Admin | Only the user with that UID runs these |
| `/etc/containers/systemd/users/` | Admin | Every user runs these at login |
| `/usr/share/containers/systemd/users/$UID/` | Distribution package | Only that UID |
| `/usr/share/containers/systemd/users/` | Distribution package | Every user |

Rootful (system) units use a different set: `/run/containers/systemd/`, `/etc/containers/systemd/` and `/usr/share/containers/systemd/`. They need root and are out of scope for this course.

The generator also searches subdirectories of these paths. `podman quadlet install --application <name>` relies on that: it puts an application's files in `~/.config/containers/systemd/<name>/`.

For rootless development and production on a single-user server, use `~/.config/containers/systemd/`.

```bash
mkdir -p ~/.config/containers/systemd  # ensure the directory exists
```


[↑ Back to TOC](#table-of-contents)

## Unit File Types

Quadlet recognizes these file extensions. Every one becomes a `.service` unit; the name is what you pass to `systemctl --user`. The names below were checked with the generator dry-run on Podman 6.1.4.

| File | Purpose | Generated service | Service `Type=` | Since |
|---|---|---|---|---|
| `web.container` | Run a container | `web.service` | `notify` | 4.4 |
| `web.pod` | Create a pod (shared namespaces) | `web-pod.service` | `forking` | 5.0 |
| `web.kube` | Run a Kubernetes YAML (`podman kube play`) | `web.service` | `notify` | 4.4 |
| `data.volume` | Create a named volume | `data-volume.service` | `oneshot` | 4.4 |
| `net.network` | Create a named network | `net-network.service` | `oneshot` | 4.4 |
| `base.image` | Pull an image | `base-image.service` | `oneshot` | 4.8 |
| `app.build` | Build an image from a Containerfile | `app-build.service` | `oneshot` | 5.2 |
| `cfg.artifact` | Pull an OCI artifact (`podman artifact pull`) | `cfg-artifact.service` | `oneshot` | 5.7 |

Two more names you will see:

- A `.quadlets` file holds several units separated by `---` lines, each with a `# FileName=<name>` comment. It is only an install format: `podman quadlet install app.quadlets` (Podman 5.8 and later) splits it into ordinary unit files. The generator never reads `.quadlets` files itself.
- Drop-in directories such as `web.container.d/10-override.conf` change a unit without editing it, the same way systemd drop-ins work.

Other units refer to a Quadlet file by its file name, not its service name: `Network=net.network`, `Volume=data.volume:/data`, `Image=base.image`, `Image=app.build`, `Pod=web.pod`. Quadlet translates the reference into the real object name and adds `Requires=` and `After=` on the matching service.

> **Changed in Podman 6:** the keys for each type are now documented in their own man pages: `podman-container.unit(5)`, `podman-pod.unit(5)`, `podman-kube.unit(5)`, `podman-volume.unit(5)`, `podman-network.unit(5)`, `podman-image.unit(5)` and `podman-build.unit(5)`. `podman-systemd.unit(5)` keeps the overview: search paths, service types, drop-ins and templates. Podman 6.0 also added `UID=`, `GID=` and `Options=` to `.volume` units, and 6.1 added `ImageVolume=` to `.container` units. See [Appendix 95](95-podman-6-changes.md).

> **Podman 5.x:** all keys are in the single `podman-systemd.unit(5)` page. `.artifact` units need 5.7 or later, `.quadlets` files need 5.8 or later.


[↑ Back to TOC](#table-of-contents)

## Anatomy of a .container Unit

A `.container` file has INI-style sections. The block below is a **key catalog**. Do not run it as the official nginx image: that image starts as root, binds port 80, and writes a pid file. `User=1001:1001`, `ReadOnly=true`, and `DropCapability=ALL` together will not serve. The lab unit in `examples/quadlet/hello-nginx.container` is the one you start.

```ini
[Unit]
# Standard systemd [Unit] section — metadata and dependencies
Description=Hello nginx demo
# No After=network-online.target: in a user unit it does nothing. Quadlet adds
# Wants= and After=podman-user-wait-network-online.service for you.
# Network=labnet.network below also adds Requires= and After=labnet-network.service.

[Container]
# The image to run (pin by digest in production):
Image=docker.io/library/nginx:stable
# Port mapping (host IP:host port:container port). 127.0.0.1 keeps it local:
PublishPort=127.0.0.1:10121:80
# Named network defined in labnet.network:
Network=labnet.network
# Named volume defined in labdata.volume:
Volume=labdata.volume:/data
# Secret defined via `podman secret create`:
Secret=db_password
# Drop all capabilities (security hardening). The key is DropCapability=, not CapDrop=.
DropCapability=ALL
# SecurityLabelDisable=false keeps SELinux on. It does not block setuid.
# NoNewPrivileges=true is the setuid control:
SecurityLabelDisable=false
NoNewPrivileges=true
# Read-only root filesystem:
ReadOnly=true
# tmpfs for nginx writable paths:
Tmpfs=/var/cache/nginx
Tmpfs=/var/run
# Run as UID 1001:
User=1001:1001
# Memory and PID limits:
Memory=128m
PidsLimit=50
# Optional: override container name (default is systemd-<unit>):
ContainerName=hello-nginx

[Service]
# Restart policy:
Restart=on-failure
RestartSec=5s
# Timeout before systemd considers start failed:
TimeoutStartSec=30

[Install]
# Start when the user's default target is reached (boot-safe with linger):
WantedBy=default.target
```

Key `[Container]` fields map to `podman run` flags:

| Quadlet key | Equivalent podman run flag |
|---|---|
| `Image=` | positional image argument |
| `PublishPort=` | `-p host:container` |
| `Network=` | `--network` |
| `Volume=` | `-v` |
| `Secret=` | `--secret` |
| `DropCapability=` | `--cap-drop` |
| `AddCapability=` | `--cap-add` |
| `ReadOnly=true` | `--read-only` |
| `Tmpfs=` | `--tmpfs` |
| `User=` | `--user` |
| `Memory=` | `--memory` |
| `NoNewPrivileges=true` | `--security-opt no-new-privileges` |
| `Environment=` | `-e KEY=VALUE` |
| `Exec=` | command override (like CMD) |


[↑ Back to TOC](#table-of-contents)

## How "Enable" Works for Quadlet

Quadlet units are generated at **daemon-reload** time, not at `systemctl enable` time. The lifecycle is:

```mermaid
flowchart TD
    A["Write .container file<br/>to ~/.config/containers/systemd/"] --> B["systemctl --user daemon-reload"]
    B --> C["Quadlet generator runs<br/>emits .service unit in memory"]
    C --> D{"[Install] section present?"}
    D -->|"WantedBy=default.target"| E["systemd creates .wants/ symlink<br/>Unit starts at boot (with linger)"]
    D -->|"No [Install]"| F["Unit exists but does NOT<br/>auto-start at boot"]
    E --> G["systemctl --user start <name>.service"]
    F --> G
    G --> H["Container running"]
```

Important:
- You generally do **not** need to run `systemctl enable` manually for Quadlet units. The `[Install]` section + `daemon-reload` is sufficient.
- If you remove a Quadlet file, run `daemon-reload` again — the generated unit disappears.
- If you edit a Quadlet file, run `daemon-reload` then `restart` the service.


[↑ Back to TOC](#table-of-contents)

## Helpful Podman Commands

`podman quadlet` has four subcommands (Podman 5.6 and later):

| Command | Does |
|---|---|
| `podman quadlet install [--replace] [--application NAME] FILE [EXTRA...]` or `DIR` | Copy one Quadlet file (plus non-Quadlet extras), a directory (needs `--application`) or a `.quadlets` file into `~/.config/containers/systemd/` and run `daemon-reload` |
| `podman quadlet list` (alias `ls`) | List installed units: name, service name, path, status, application, pod |
| `podman quadlet print NAME` (alias `cat`) | Print an installed unit file as it is on disk |
| `podman quadlet rm NAME...` | Delete unit files and run `daemon-reload` |

List all Quadlet definitions Podman finds for your user:

```bash
podman quadlet list                                   # NAME, UNIT NAME, PATH ON DISK, STATUS, APPLICATION, POD
podman quadlet list --noheading --format '{{.Name}}'  # names only, for scripts
podman quadlet list --filter 'name=hello*'            # filter by name
```

Print an installed Quadlet file:

```bash
podman quadlet print hello-nginx.container  # prints the file exactly as written, not the generated service
```

`print` does not fill in defaults or show the generated command. To see what systemd will actually run, use the generator dry-run or `systemctl --user cat`.

Dry-run the user generator (shows every unit it would generate, and every error):

```bash
/usr/lib/systemd/user-generators/podman-user-generator --dryrun  # dry-run the rootless generator
```

The man page shows the equivalent long form, `/usr/lib/systemd/system-generators/podman-system-generator --user --dryrun`. Both are links to the same `/usr/libexec/podman/quadlet` binary.

Show the generated service unit:

```bash
systemctl --user cat hello-nginx.service  # show generated .service unit content
```

[↑ Back to TOC](#table-of-contents)

## Installing Units: podman quadlet or cp

There are two ways to put a unit file where the generator finds it. Both end in the same place.

**`podman quadlet install` (primary in this course):**

```bash
podman quadlet install examples/quadlet/hello-nginx.container           # copies the file, then runs daemon-reload
podman quadlet install --replace examples/quadlet/hello-nginx.container # overwrite after you edit the repo copy
podman quadlet rm hello-nginx.container                                 # delete the file, then daemon-reload
```

Without `--replace`, installing a unit that is already there fails with `a Quadlet with name hello-nginx.container already exists, refusing to overwrite`. After `--replace` you still need `systemctl --user restart` to run the new definition.

Units that need other files with them, such as a `.kube` unit and its YAML, are installed as an **application**. Podman puts the files in a subdirectory named after the application and removes them together:

```bash
podman quadlet install --application webpod examples/quadlet/webpod.kube examples/quadlet/webpod.yaml
# -> ~/.config/containers/systemd/webpod/webpod.kube and webpod.yaml
podman quadlet list                       # the APPLICATION column shows webpod
podman quadlet rm --recursive webpod      # removes both files
```

> **Changed in Podman 6:** installed applications are tracked in subdirectories of `~/.config/containers/systemd/`. Installing a directory needs `--application <name>` (without it: `application name cannot be empty when installing from directory`), and extra non-Quadlet files such as a YAML file are only accepted as part of an application. Removing any unit of an application removes the whole application, and `podman quadlet rm` refuses to do that unless you pass `--recursive`. See [Appendix 95](95-podman-6-changes.md).

**The manual way (`cp` + `daemon-reload`):**

```bash
mkdir -p ~/.config/containers/systemd
cp examples/quadlet/hello-nginx.container ~/.config/containers/systemd/
systemctl --user daemon-reload
# remove:
rm -f ~/.config/containers/systemd/hello-nginx.container
systemctl --user daemon-reload
```

Use the manual way when you deploy with a configuration tool, or on Podman older than 5.6.

> **Podman 5.x:** `podman quadlet install/list/print/rm` arrived in 5.6. On 5.0–5.5, use `cp` + `systemctl --user daemon-reload`.


[↑ Back to TOC](#table-of-contents)

## Lab: Your First Quadlet Container

Use the example unit from the course repo:

- `examples/quadlet/hello-nginx.container`

**Install:**

```bash
podman quadlet install examples/quadlet/hello-nginx.container                  # copy to ~/.config/containers/systemd/ + daemon-reload
podman quadlet list                                                            # hello-nginx.container -> hello-nginx.service
systemctl --user start hello-nginx.service                                     # start the service
systemctl --user status hello-nginx.service                                    # show status
```

Manual alternative (or Podman 5.5 and older): `cp examples/quadlet/hello-nginx.container ~/.config/containers/systemd/ && systemctl --user daemon-reload`.

**Verify HTTP response** from the host. The unit publishes `127.0.0.1:10121:80`. `nginx:stable` has no `wget`.

```bash
curl -fsS http://127.0.0.1:10121/ | head  # verify nginx responds
podman port systemd-hello-nginx          # show published ports
```

**View logs:**

```bash
journalctl --user -u hello-nginx.service -n 50 --no-pager  # view container logs via journald
```

**Stop and clean up:**

```bash
systemctl --user stop hello-nginx.service                                      # stop the service
podman quadlet rm hello-nginx.container                                        # remove the file + daemon-reload
```

Manual alternative: `rm -f ~/.config/containers/systemd/hello-nginx.container && systemctl --user daemon-reload`.

Notes:

- The running container name is `systemd-<unit>` by default unless you set `ContainerName=` in the unit.
- Quadlet supports the majority of `podman run` flags via `[Container]` keys — see the Podman docs for the full list.


[↑ Back to TOC](#table-of-contents)

## Lab: Pre-Create a Network and Volume (Quadlet)

Using `.network` and `.volume` units decouples infrastructure objects from containers. This allows:
- Clean `Requires=` / `After=` dependency chains.
- Volumes and networks survive container restarts.
- Safe cleanup (stop units, then remove objects).

Use the example units:

- `examples/quadlet/labnet.network`
- `examples/quadlet/labdata.volume`

**Install:**

```bash
podman quadlet install examples/quadlet/labnet.network                        # one Quadlet file per install
podman quadlet install examples/quadlet/labdata.volume                         # each install runs daemon-reload
systemctl --user start labnet-network.service                                  # create network
systemctl --user start labdata-volume.service                                  # create volume
```

**Verify objects exist:**

```bash
podman network ls | grep labnet   # list networks, expect labnet
podman volume ls | grep labdata   # list volumes, expect labdata
```

**View logs for a network/volume unit (useful for debugging):**

```bash
journalctl --user -u labnet-network.service -n 20 --no-pager  # view network unit logs
```

**Cleanup:**

```bash
systemctl --user stop labnet-network.service || true           # stop network unit
systemctl --user stop labdata-volume.service || true           # stop volume unit
podman quadlet rm --ignore labnet.network labdata.volume       # remove both files + daemon-reload
podman network rm --ignore labnet                              # remove network object (--ignore: Podman 6.1+)
podman volume rm --ignore labdata                              # remove volume object (data loss!)
```


[↑ Back to TOC](#table-of-contents)

## Debugging Quadlet Syntax

If `systemctl --user daemon-reload` succeeds but your service is not found, the generator likely failed silently.

**Step 1: Run the generator in dry-run mode to see errors:**

```bash
/usr/lib/systemd/user-generators/podman-user-generator --dryrun  # dry-run generator, shows errors
```

To check only some files, point the generator at a directory that holds just those files:

```bash
QUADLET_UNIT_DIRS=$PWD/examples/quadlet /usr/lib/systemd/user-generators/podman-user-generator --dryrun
```

**Step 2: Analyze the generated unit:**

```bash
systemd-analyze --user --generators=true verify hello-nginx.service  # verify unit syntax
```

**Step 3: Check journal for generator errors:**

```bash
journalctl --user -b -p err -n 50 --no-pager  # show boot errors for this session
```

**Common mistakes:**

| Mistake | Symptom | Fix |
|---|---|---|
| Unknown `[Container]` key | Service not generated at all | Check spelling, consult `podman-container.unit(5)` (Podman 6) or `podman-systemd.unit(5)` |
| Wrong network reference | Container fails to start | Use `Network=labnet.network` (with extension) |
| Wrong volume reference | Container fails to start | Use `Volume=labdata.volume:/path` |
| Missing `daemon-reload` after edit | Old version still running | Always `daemon-reload` after editing |
| File in wrong directory | Generator ignores file | Confirm it is in `~/.config/containers/systemd/` (or a subdirectory); `podman quadlet list` shows what Podman found |
| Extra whitespace in value | Silent parse failure | No trailing spaces in INI values |

**Minimal debugging workflow:**

1. Start with the smallest possible `.container` file (just `Image=`).
2. `daemon-reload` and `start` — does it work?
3. Add one option at a time until you find the failing key.


[↑ Back to TOC](#table-of-contents)

## Dependencies Between Quadlets

Quadlet translates symbolic references between `.container`, `.network`, `.volume` files into proper systemd `After=` / `Requires=` relationships.

**Pattern:**

```ini
# In your .container file:
[Container]
Network=labnet.network
Volume=labdata.volume:/data
# Quadlet adds these to the generated service for you:
#   Requires=labnet-network.service   After=labnet-network.service
#   Requires=labdata-volume.service   After=labdata-volume.service
```

You can also write the dependency yourself with the Quadlet file name, for example `Requires=labnet.network` and `After=labnet.network` in `[Unit]`. Quadlet translates `Wants`, `Requires`, `Requisite`, `BindsTo`, `PartOf`, `Upholds`, `Conflicts`, `Before` and `After` entries that name Quadlet files.

```mermaid
graph LR
    A["labnet.network<br/>→ labnet-network.service"] --> C
    B["labdata.volume<br/>→ labdata-volume.service"] --> C
    C["myapp.container<br/>→ myapp.service"]
    C --> D["Running container<br/>on labnet, with labdata"]
```

This prevents race conditions on boot where the container starts before its network or volume exists.

**Multi-container chains** (e.g., database before app):

```ini
# app.container — depends on db.container
[Unit]
After=db.container
Requires=db.container
```

`After=` only waits until `db.service` is **started**. By default a `.container` service counts as started as soon as the container process is running, which is before MariaDB accepts connections.

To make systemd wait until the database is **healthy**, give the database a health check and set `Notify=healthy`:

```ini
# db.container
[Container]
Image=docker.io/library/mariadb:11.8
HealthCmd=healthcheck.sh --connect --innodb_initialized
HealthInterval=10s
HealthStartPeriod=30s
HealthRetries=5
# Report "started" to systemd only after the first passing health check:
Notify=healthy
# Kill the container if it turns unhealthy, so the start fails fast:
HealthOnFailure=kill

[Service]
# The first start can include an image pull and database initialisation:
TimeoutStartSec=300
```

Now `db.service` stays in `activating` until the health check passes, and `app.service` (with `After=db.container`) starts only then. This is the Quadlet version of Docker Compose `depends_on: condition: service_healthy`. If the check fails, `HealthOnFailure=kill` stops the container and the start fails at once. Without it, the start fails only after `TimeoutStartSec=`. Your app should still retry its connection, because a database can restart later.


[↑ Back to TOC](#table-of-contents)

## Upgrades and Rollback

The Quadlet upgrade pattern is designed to be **safe and reversible**:

```mermaid
sequenceDiagram
    participant Ops
    participant Quadlet as "Quadlet unit file"
    participant systemd

    Note over Ops: Record current digest before upgrade
    Ops->>Ops: OLD_DIGEST=$(podman inspect --format={{.Digest}} myimage:tag)
    Ops->>Ops: podman pull myimage@sha256:NEW_DIGEST
    Ops->>Quadlet: Update Image= to new digest
    Ops->>systemd: systemctl --user daemon-reload
    Ops->>systemd: systemctl --user restart myapp.service
    systemd->>Ops: Service started
    Ops->>Ops: Verify service healthy
    Note over Ops: If something is wrong:
    Ops->>Quadlet: Revert Image= to OLD_DIGEST
    Ops->>systemd: systemctl --user daemon-reload
    Ops->>systemd: systemctl --user restart myapp.service
```

**Rule: always record the previous digest before upgrading.**

```bash
# Before upgrade:
OLD=$(podman inspect --format='{{.Digest}}' docker.io/library/nginx:stable)
echo "Rollback digest: $OLD"  # save this

# After pull and test:
podman pull docker.io/library/nginx:stable         # pull new version
NEW=$(podman inspect --format='{{.Digest}}' docker.io/library/nginx:stable)
# Update unit: Image=docker.io/library/nginx@sha256:<NEW>
```


[↑ Back to TOC](#table-of-contents)

## Restart Policies

Quadlet `[Service]` section accepts all standard systemd restart directives:

| `Restart=` value | When it restarts |
|---|---|
| `no` | Never (manual restart only) |
| `on-failure` | Only on non-zero exit codes |
| `on-abnormal` | On signal/timeout/watchdog failure |
| `always` | Always, including clean exits |

`unless-stopped` is a `podman run --restart` value, not a systemd one. Quadlet copies `[Service] Restart=` through unchanged, and systemd does not refuse the unit. It logs `Failed to parse Restart=unless-stopped, ignoring: Invalid argument` and uses its default, `Restart=no`, so the service silently never restarts. Check with `systemd-analyze --user verify` or the journal.

`on-failure` is the safest default — it will not loop-restart if the container exits cleanly during shutdown. Lab units in this course (`hello-nginx.container`, the capstone units, `autoupdate-nginx.container`) use `Restart=always` so a clean exit still brings the service back. That is a choice for a service you want up, not a second name for `unless-stopped`.

Pair with `RestartSec=` to add a backoff delay:

```ini
[Service]
Restart=on-failure
RestartSec=5s     # wait 5 seconds before restarting after a failure
```


[↑ Back to TOC](#table-of-contents)

## Secrets

Do not store secret material in unit files — not in `Environment=` lines, not in `Exec=` commands, not anywhere in the unit.

The correct pattern:

1. Create a Podman secret with `read -rs` (Module 4). A literal `printf '%s' 'value' | podman secret create` is still shell history.
2. Reference it by name in the unit: `Secret=myapp_db_password`
3. The container reads from `/run/secrets/myapp_db_password`.

```ini
[Container]
Secret=myapp_db_password
# App reads: open('/run/secrets/myapp_db_password').read().strip()
```

See `modules/11a-quadlet-secrets.md` for the full lab with rotation.

For distributed or encrypted-at-rest secrets, see `modules/90-external-secrets-survey.md`.


[↑ Back to TOC](#table-of-contents)

## Checkpoint

- You can write a `.container` Quadlet unit from scratch.
- You can start/stop a container via systemd user services.
- You can find logs in journald with `journalctl --user`.
- You can debug why a unit did not generate (dry-run generator).
- You can wire up `After=` / `Requires=` dependencies between Quadlet units.
- You understand the upgrade/rollback pattern with digest pinning.


[↑ Back to TOC](#table-of-contents)

## Quick Quiz

1) What is the Quadlet generator, and when does it run?

2) You edit the repo copy of an installed `.container` file. Which commands make the change take effect (with `podman quadlet`, and the manual way)?

3) Your app container keeps starting before the database container is ready. What do you add to the app unit, and what do you add to the database unit?

4) What is the default container name when using Quadlet, and how do you override it?

5) Why is `Restart=always` potentially dangerous for a container that exits cleanly on shutdown?

6) You run `systemctl --user start myapp.service` and get "Unit not found". What is the most likely cause and how do you diagnose it?


[↑ Back to TOC](#table-of-contents)

## Further Reading

- Quadlet and Podman systemd integration: https://docs.podman.io/en/latest/markdown/podman-systemd.unit.5.html
- `podman-quadlet(1)`: https://docs.podman.io/en/latest/markdown/podman-quadlet.1.html
- Per-type unit man pages (Podman 6): https://docs.podman.io/en/latest/markdown/podman-container.unit.5.html (and `podman-pod.unit.5`, `podman-volume.unit.5`, ...)
- What changed in Podman 6: [Appendix 95](95-podman-6-changes.md)
- systemd unit basics: https://www.freedesktop.org/software/systemd/man/latest/systemd.unit.html
- systemd user services: https://www.freedesktop.org/software/systemd/man/latest/systemd.service.html
- journald: https://www.freedesktop.org/software/systemd/man/latest/journald.html
- loginctl enable-linger: https://www.freedesktop.org/software/systemd/man/latest/loginctl.html


[↑ Back to TOC](#table-of-contents)

---

© 2026 UncleJS — Licensed under [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/)
