# Module 14: Maintenance and Auto-Updates
[![CC BY-NC-SA 4.0](https://img.shields.io/badge/License-CC%20BY--NC--SA%204.0-lightgrey)](../LICENSE.md)
[![RHEL 10](https://img.shields.io/badge/platform-RHEL%2010-red)](https://access.redhat.com/products/red-hat-enterprise-linux)
[![Podman](https://img.shields.io/badge/Podman-rootless-purple)](https://podman.io)

<a id="table-of-contents"></a>

## Table of Contents

- [Learning Goals](#learning-goals)
- [What Auto-Update Is](#what-auto-update-is)
- [How It Works — Internals](#how-it-works--internals)
- [Tags, Digests, and Policy](#tags-digests-and-policy)
- [The io.containers.autoupdate Label](#the-iocontainersautoupdate-label)
- [Lab: Enable Registry Auto-Update (Single Service)](#lab-enable-registry-auto-update-single-service)
- [Healthchecks and Auto-Rollback](#healthchecks-and-auto-rollback)
- [Automating Auto-Update with a systemd Timer](#automating-auto-update-with-a-systemd-timer)
- [Rollback Plan (Required If You Auto-Update)](#rollback-plan-required-if-you-auto-update)
- [Safe Rollout Rules](#safe-rollout-rules)
- [Routine Maintenance Tasks](#routine-maintenance-tasks)
- [Checkpoint](#checkpoint)
- [Quick Quiz](#quick-quiz)
- [Further Reading](#further-reading)

Auto-updates can be useful, but they are a policy decision — not a default.


[↑ Back to TOC](#table-of-contents)

## Learning Goals

- Explain what Podman auto-update does and what it does not do.
- Configure a Quadlet-managed container for registry-based auto-update.
- Understand the `io.containers.autoupdate` label and its values.
- Build a safe rollout + rollback plan.
- Understand when digest pinning is safer than tag-based auto-update.
- Know the routine maintenance tasks for a Podman host.


[↑ Back to TOC](#table-of-contents)

## What Auto-Update Is

`podman auto-update` is a command that:

1. Finds all running containers labeled with `io.containers.autoupdate`.
2. Checks if a newer image is available (by pulling from the registry).
3. If yes: restarts the systemd unit that manages the container.

```mermaid
flowchart TD
    A["podman auto-update<br/>(manual or via timer)"] --> B["Find containers with<br/>io.containers.autoupdate label"]
    B --> C{"label = registry?"}
    C -->|"Yes"| D["Pull image from registry"]
    D --> E{"Digest changed?"}
    E -->|"Yes"| F["systemctl restart <unit>"]
    E -->|"No"| G["No-op — already up to date"]
    C -->|"local"| H["Check if local image changed<br/>(e.g., after manual build)"]
    F --> I{"systemd start reaches ready?<br/>Notify=healthy"}
    I -->|"Yes"| J["Update complete"]
    I -->|"No, and --rollback"| K["Revert to previous image<br/>restart unit"]
```

What it **cannot** do by itself:

- Perform multi-step database migrations before restarting.
- Coordinate updates across multiple hosts simultaneously.
- Guarantee backward compatibility between versions.
- Drain connections before restarting.


[↑ Back to TOC](#table-of-contents)

## How It Works — Internals

When `podman auto-update` detects a new image and restarts a unit:

1. It pulls the new image and records the old image digest.
2. It calls `systemctl restart <unit>` — the unit stops the old container and starts a new one with the new image.
3. If the unit has `Notify=healthy` and you passed `--rollback`, systemd keeps the unit in `activating` until the healthcheck passes.
4. If the healthcheck never passes, the start fails and auto-update reverts to the old image and restarts. Without `Notify=healthy`, systemd marks the unit started and nothing rolls back.

The unit must be a Quadlet-generated service for this to work. Auto-update does not manage containers started with bare `podman run`.

```mermaid
sequenceDiagram
    participant Timer as "systemd timer<br/>(optional)"
    participant AU as "podman auto-update"
    participant Registry
    participant systemd
    participant Container

    Timer->>AU: trigger
    AU->>Registry: pull image (check digest)
    Registry->>AU: new digest available
    AU->>AU: record old digest for rollback
    AU->>systemd: systemctl restart myapp.service
    systemd->>Container: stop old container
    systemd->>Container: start new container (new image)
    Note over systemd: Notify=healthy keeps the unit activating
    alt healthcheck passes
        systemd->>AU: unit is ready
        AU->>AU: update complete
    else start fails
        AU->>systemd: restart with the previous image
        AU->>AU: log rollback event
    end
```


[↑ Back to TOC](#table-of-contents)

## Tags, Digests, and Policy

Auto-update works with **tags** (mutable pointers like `:stable`, `:latest`, `:3.2`). Tags can move — `:stable` today may point to a different image tomorrow. This is what enables auto-update to detect changes.

Digest pinning (e.g., `@sha256:abc123...`) is **immutable** — it always refers to the exact same bytes. Auto-update cannot move a digest — there is nothing to update.

```mermaid
flowchart LR
    T["Tag: nginx:stable"] -->|"can move"| I1["Image A (sha256:aaa...)"]
    T -->|"after update"| I2["Image B (sha256:bbb...)"]
    D["Digest: nginx@sha256:aaa..."] -->|"always points to"| I1

    style T fill:#1a3a1a,color:#ccffcc
    style D fill:#3a1a1a,color:#ffcccc
```

**Choose intentionally:**

| Strategy | Tag | Digest pinned |
|---|---|---|
| Always latest patch automatically | ✅ Use tag + auto-update | ❌ Cannot auto-update |
| Reproducible, audited upgrades | ❌ Tags drift | ✅ Explicit digest bump |
| Regulated environment | Only if you have monitoring + rollback | Default choice |
| Development server | Acceptable | Overkill |

In regulated or production environments, **digest pinning is the default**. Auto-update with tags is an operational choice that requires monitoring, rollback readiness, and health checks.


[↑ Back to TOC](#table-of-contents)

## The io.containers.autoupdate Label

For `podman auto-update` to manage a container, the container (or its image) must have the label:

```
io.containers.autoupdate=registry
```

In a Quadlet `.container` file, set it with:

```ini
[Container]
AutoUpdate=registry
```

This translates to `--label io.containers.autoupdate=registry` on the `podman run` command.

Possible values:

| Value | Behaviour |
|---|---|
| `registry` | Pull from registry, compare digest, restart if changed |
| `local` | Only check local image store — useful after a local `podman build` |
| (absent) | Container is ignored by `podman auto-update` |

For the `local` policy, this is useful when you build images locally with a CI step and want systemd to restart on a new local build.


[↑ Back to TOC](#table-of-contents)

## Lab: Enable Registry Auto-Update (Single Service)

Use the provided example unit:

- `examples/quadlet/autoupdate-nginx.container`

**Step 1: Install the unit:**

```bash
podman quadlet install examples/quadlet/autoupdate-nginx.container             # copy to ~/.config/containers/systemd/ + daemon-reload
systemctl --user start autoupdate-nginx.service                                # start service (waits for the first healthy check)
systemctl --user status autoupdate-nginx.service                               # verify running
curl -sS -o /dev/null -w '%{http_code}\n' http://127.0.0.1:10123/               # expect 200
```

Manual alternative (or Podman 5.5 and older): `cp examples/quadlet/autoupdate-nginx.container ~/.config/containers/systemd/ && systemctl --user daemon-reload`.

**Step 2: Inspect the label on the running container:**

The example unit does not set `ContainerName=`, so Podman names the container `systemd-autoupdate-nginx`. It also sets `Notify=healthy` and a `HealthCmd` the nginx image can run. That is the rollback bridge, not a label by itself.

```bash
podman inspect systemd-autoupdate-nginx --format='{{index .Config.Labels "io.containers.autoupdate"}}'  # should print: registry
```

**Step 3: Trigger auto-update manually:**

```bash
podman auto-update  # check registry for updates, restart labeled units if changed
```

Expected output: shows which containers were checked and whether any were updated.

**Step 4: Trigger with verbose output:**

```bash
podman auto-update --dry-run  # show what WOULD be updated without actually restarting
```

**Step 5: Observe via journald:**

```bash
journalctl --user -u autoupdate-nginx.service -n 100 --no-pager  # view container logs and restarts
```

**Step 6: Check for a systemd timer (if available on your distro):**

```bash
systemctl --user list-unit-files | grep auto-update  # look for podman-auto-update.timer
```

If present, you can enable it to run auto-update on a schedule.

**Cleanup:**

```bash
systemctl --user stop autoupdate-nginx.service                                         # stop
podman quadlet rm autoupdate-nginx.container                                           # remove unit + daemon-reload
```


[↑ Back to TOC](#table-of-contents)

## Healthchecks and Auto-Rollback

`podman auto-update` rolls back when the **systemd start fails**. `--rollback` defaults to true. A `HealthCmd=` alone does not fail the start: with the default notify mode, systemd marks the service started when the container process starts, and a later healthcheck failure does not roll the image back.

The bridge is Quadlet `Notify=healthy`. The dry-run turns that into `--sdnotify=healthy`, so the unit stays `activating` until the healthcheck passes. If it never passes, the start fails and auto-update restores the previous image.

`HealthCmd` is passed to `/bin/sh -c`. Do not prefix `CMD-SHELL`. The official nginx image has no `curl`. It does have bash, and bash can open `/dev/tcp`.

```ini
[Container]
Image=docker.io/library/nginx:stable
AutoUpdate=registry
HealthCmd=bash -c 'echo > /dev/tcp/127.0.0.1/80'
HealthInterval=10s
HealthTimeout=3s
HealthRetries=3
HealthStartPeriod=5s
Notify=healthy
HealthOnFailure=kill

[Service]
TimeoutStartSec=300
```

`Notify=healthy` alone has a gap. While the unit is starting, a failing healthcheck only marks the container `unhealthy`; the container keeps running, so systemd keeps waiting until `TimeoutStartSec=` runs out. With the old example value of 900 seconds, a bad image held the unit in `activating` for 15 minutes before the rollback began.

`HealthOnFailure=kill` closes the gap: once the container turns unhealthy (here after the 5 s start period plus 3 failed checks 10 s apart, about 40 s), Podman kills it, the start fails at once, and auto-update rolls back. `TimeoutStartSec=300` is still needed as an upper bound, because the first start also pulls the image. Other `HealthOnFailure=` values are `none` (the default), `restart` and `stop`.

**Running auto-update with rollback** (already the default; the flag makes it explicit):

```bash
podman auto-update --rollback
```

If the new image's healthcheck never succeeds, the service start fails and Podman reverts to the previous image.

**Check rollback events:**

```bash
podman auto-update --rollback 2>&1  # stderr shows rollback events
journalctl --user -b -n 100 --no-pager | grep -i autoupdate  # look for auto-update log entries
```


[↑ Back to TOC](#table-of-contents)

## Automating Auto-Update with a systemd Timer

Fedora and RHEL ship a user timer at `/usr/lib/systemd/user/podman-auto-update.timer` and a matching service. The packaged service runs `podman auto-update` (rollback already defaults on). Enable that timer. Do not write `~/.config/systemd/user/podman-auto-update.service`: a file with the same name masks the packaged unit.

```bash
systemctl --user list-unit-files 'podman-auto-update.*'
systemctl --user enable --now podman-auto-update.timer
systemctl --user list-timers podman-auto-update.timer
```

Rollback still depends on `Notify=healthy` on each container unit you want rolled back. The timer does not add that for you.


[↑ Back to TOC](#table-of-contents)

## Rollback Plan (Required If You Auto-Update)

**You must have a rollback plan before enabling auto-update in production.** This is not optional.

Minimum rollback plan:

1. **Record the previous working digest** before updating (or have a way to retrieve it from the registry).
2. **Pin and restart**: update the Quadlet unit with the previous digest and restart.
3. **Monitoring**: detect restart loops quickly (alert on `systemd unit restarted >3 times in 5 minutes`).

```mermaid
flowchart TD
    A["Auto-update triggers"] --> B{"systemd start reaches ready?<br/>Notify=healthy"}
    B -->|"Yes"| C["Update complete<br/>Record new digest as known-good"]
    B -->|"No"| D["Rollback: set Image= to old digest"]
    D --> E["systemctl --user daemon-reload"]
    E --> F["systemctl --user restart myapp.service"]
    F --> G["Alert on-call: rollback occurred"]
    G --> H["Investigate: check logs<br/>podman diff<br/>compare changelogs"]
```

If you rely on tags (mutable), your rollback procedure needs to:

- Pin to the specific old digest (record it before the update).
- Or maintain a local image cache/registry with the previous version.

```bash
# Record the registry digest BEFORE auto-update runs.
# podman inspect on the container returns an image ID, not this digest.
PREV=$(podman image inspect docker.io/library/nginx:stable --format '{{.Digest}}')
echo "Rollback digest: $PREV"

# To rollback manually:
# Edit unit: Image=docker.io/library/nginx@${PREV}
# PREV already starts with sha256:. Do not add a second prefix.
# Then:
systemctl --user daemon-reload && systemctl --user restart myapp.service
```


[↑ Back to TOC](#table-of-contents)

## Safe Rollout Rules

1. **Prefer digest-pinned images for production** unless you explicitly accept the risk of tag-based updates.
2. **Set `Notify=healthy` and a `HealthCmd` the image can run** before enabling auto-update. A healthcheck that runs after systemd already marked the unit started does not roll the image back.
3. **Test in staging first**: auto-update staging, verify, then allow production.
4. **Alert on restart loops**: a container restarting 5 times in 2 minutes is a signal.
5. **Coordinate with DB migrations**: if your update includes a DB schema migration, auto-update is not the right tool — use a controlled deploy.
6. **Document which services have auto-update enabled**: make it visible in your runbook.

Treat auto-update as an **operational feature**, not a convenience hack.


[↑ Back to TOC](#table-of-contents)

## Routine Maintenance Tasks

Beyond auto-update, here are the routine Podman maintenance tasks you should schedule:

**Prune unused images** (safe to run regularly — only removes images with no running containers):

```bash
podman image prune -f  # remove dangling (untagged) images
podman image prune -a -f  # remove ALL images not used by any container (more aggressive)
```

**Prune stopped containers:**

```bash
podman container prune -f  # remove all stopped containers
```

**Prune unused volumes** (⚠️ DATA LOSS — only run if you are sure):

```bash
podman volume prune -f  # remove volumes not used by any container
```

**Prune everything unused at once:**

```bash
podman system prune -f  # stopped containers, unused networks, dangling images; volumes stay
podman system prune -a -f  # also unused images; volumes stay
podman system prune --volumes -f  # also unused volumes (destructive)
```

**Check disk usage:**

```bash
podman system df  # show disk usage by images, containers, volumes
```

**Recommended maintenance schedule:**

| Task | Frequency | Risk |
|---|---|---|
| `podman image prune -f` | Weekly | Low |
| `podman container prune -f` | Daily | Low |
| `podman system df` | Weekly (just observing) | None |
| `podman auto-update` | Daily (if enabled) | Medium — requires rollback plan |
| `podman volume prune` | Manual only | High — DATA LOSS |


[↑ Back to TOC](#table-of-contents)

## Checkpoint

- You can explain what `podman auto-update` does and what it requires (Quadlet-managed + label).
- You can explain the difference between tag-based auto-update and digest pinning.
- You can enable auto-update for a single service using `AutoUpdate=registry` in a Quadlet unit.
- You can articulate a minimum rollback plan.
- You can set up a systemd timer to run auto-update on a schedule.
- You know the routine maintenance commands (`image prune`, `container prune`, `system df`).


[↑ Back to TOC](#table-of-contents)

## Quick Quiz

1) Why can auto-update increase risk for stateful services (e.g., a database)?

2) What must exist before you turn on auto-update in production?

3) You have `Image=docker.io/library/nginx@sha256:abc123` in your Quadlet unit. Will `podman auto-update` do anything? Why?

4) Auto-update restarts the unit. The new container's healthcheck never passes, and you passed `--rollback`. What happens if the unit has `Notify=healthy`? What happens if it does not?

5) What is the difference between `podman image prune -f` and `podman image prune -a -f`?

6) A container is restarting every 30 seconds. How do you tell if this is caused by auto-update or a bad restart policy?


[↑ Back to TOC](#table-of-contents)

## Further Reading

- `podman-auto-update(1)`: https://docs.podman.io/en/latest/markdown/podman-auto-update.1.html
- systemd timers: https://www.freedesktop.org/software/systemd/man/latest/systemd.timer.html
- systemd service restart policies: https://www.freedesktop.org/software/systemd/man/latest/systemd.service.html
- `podman-system-prune(1)`: https://docs.podman.io/en/latest/markdown/podman-system-prune.1.html


[↑ Back to TOC](#table-of-contents)

---

© 2026 UncleJS — Licensed under [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/)
