# Module 5: Storage (Volumes, Bind Mounts, Permissions)
[![CC BY-NC-SA 4.0](https://img.shields.io/badge/License-CC%20BY--NC--SA%204.0-lightgrey)](../LICENSE.md)
[![RHEL 10](https://img.shields.io/badge/platform-RHEL%2010-red)](https://access.redhat.com/products/red-hat-enterprise-linux)
[![Podman](https://img.shields.io/badge/Podman-rootless-purple)](https://podman.io)

<a id="table-of-contents"></a>

## Table of Contents

- [Learning Goals](#learning-goals)
- [The Three Storage Types](#the-three-storage-types)
- [Volumes](#volumes)
- [Bind Mounts](#bind-mounts)
- [tmpfs Mounts](#tmpfs-mounts)
- [Inspect Mounts](#inspect-mounts)
- [Rootless Permission Pitfalls](#rootless-permission-pitfalls)
- [podman unshare — Your Permission Debugging Tool](#podman-unshare--your-permission-debugging-tool)
- [SELinux Drill (Fedora/RHEL)](#selinux-drill-fedorarhel)
- [Lab: Persistent DB Data](#lab-persistent-db-data)
- [Volume Backup and Restore Pattern](#volume-backup-and-restore-pattern)
- [Checkpoint](#checkpoint)
- [Quick Quiz](#quick-quiz)
- [Further Reading](#further-reading)


[↑ Back to TOC](#table-of-contents)

## Learning Goals

- Choose between volumes, bind mounts, and tmpfs for the right use case.
- Use volumes for persistent state across container replacements.
- Debug rootless permission issues using `podman unshare`.
- Understand SELinux labeling (`:Z` vs `:z`) on Fedora/RHEL.
- Back up and restore named volumes.


[↑ Back to TOC](#table-of-contents)

## The Three Storage Types

```mermaid
graph TD
    subgraph "Storage types"
        WL["Writable layer<br/>(per-container, automatic)"]
        V["Named volume<br/>(Podman-managed path)"]
        B["Bind mount<br/>(you specify host path)"]
        T["tmpfs<br/>(in-memory, ephemeral)"]
    end
    WL -->|"destroyed on podman rm"| X1["Data gone"]
    V -->|"survives container rm"| X2["Data persists"]
    B -->|"tied to host path"| X3["Shared with host"]
    T -->|"in-memory only"| X4["Gone on container stop"]
```

**Decision guide:**

| Need | Use |
|---|---|
| Database data, state that must survive container replacement | Named volume |
| Config file, certificate, source code (dev) | Bind mount |
| Scratch space that must not persist (tmp, cache, PID files) | `--tmpfs` |
| Read-only root FS with writable exceptions | `--read-only --tmpfs /path` |
| Quick experiment, throwaway data | Writable layer (accept data loss) |

**The core rule**: Never store important data in the writable layer. Use a volume.


[↑ Back to TOC](#table-of-contents)

## Volumes

Named volumes are managed by Podman. You do not need to know or care where they live on disk. Podman handles permissions correctly for rootless use.

**Create and inspect:**

```bash
podman volume create dbdata             # create a named volume
podman volume ls                        # list all volumes
podman volume inspect dbdata            # show metadata: mountpoint, driver, labels
```

**Use a volume:**

```bash
podman run --rm -v dbdata:/data docker.io/library/alpine:latest \
  sh -lc 'echo hi > /data/x && echo wrote'  # write to volume
podman run --rm -v dbdata:/data docker.io/library/alpine:latest \
  sh -lc 'cat /data/x'                       # read from same volume
```

**Volume survives container removal:**

```bash
podman run --name writer -v dbdata:/data docker.io/library/alpine:latest \
  sh -lc 'echo persistent > /data/hello'   # write
podman rm writer                            # remove container
podman run --rm -v dbdata:/data docker.io/library/alpine:latest \
  cat /data/hello                           # data is still there
```

**Where volumes live on disk** (rootless):

```bash
podman volume inspect dbdata --format '{{.Mountpoint}}'  # typically ~/.local/share/containers/storage/volumes/dbdata/_data
```

**Remove a volume (⚠️ DATA LOSS):**

```bash
podman volume rm dbdata   # delete the volume and all its data
```

Do not run this yet: the "Inspect Mounts" and `podman unshare` sections below still use `dbdata`. The module cleanup at the end of "Volume Backup and Restore Pattern" removes it.

**Rename a volume** (Podman 6.1 and later):

```bash
podman volume rename dbdata appdata   # same data, new name
podman volume rename appdata dbdata   # rename it back for the rest of the module
```

> **Podman 5.x:** There is no `volume rename`. Create a new volume and copy the data with a helper container.

**Prune unused volumes:**

```bash
podman volume prune --dry-run         # list what would go: anonymous volumes not used by a container
podman volume prune --all --dry-run   # also unused named volumes such as dbdata
```

> **Changed in Podman 6:** `podman volume prune` removes only **anonymous** volumes (the ones a container created from `-v /path` or an image `VOLUME`). Named volumes are kept unless you add `--all`. Several `--filter` options on `podman volume ls` are combined with AND. See [Appendix 95](95-podman-6-changes.md).
>
> **Podman 5.x:** `podman volume prune` removes every unused volume, named or anonymous, and has no `--all` flag. Run it only after `podman volume ls` shows nothing you want to keep.


[↑ Back to TOC](#table-of-contents)

## Bind Mounts

A bind mount maps a **host filesystem path** into the container. The container sees and modifies real host files.

> **Teaching note:** bind mounts are shown here for teaching. For services, prefer named volumes (`.volume` Quadlet units).

**When to use:**

- Passing configuration files into a container.
- Development mode — mounting source code so the container sees changes live.
- Passing certificates or read-only data that lives in a known host location.

**Basic bind mount:**

```bash
mkdir -p ./mnt-demo                         # create host directory
echo "hello from host" > ./mnt-demo/hi.txt  # create a test file
podman run --rm -v ./mnt-demo:/mnt:Z \
  docker.io/library/alpine:latest cat /mnt/hi.txt  # :Z required on SELinux systems
```

**Read-only bind mount:**

```bash
podman run --rm -v ./mnt-demo:/mnt:Z,ro \
  docker.io/library/alpine:latest \
  sh -lc 'cat /mnt/hi.txt; echo nope > /mnt/x || echo "write blocked"'  # write attempt fails
```

**SELinux mount options (Fedora/RHEL):**

| Option | Meaning | Use when |
|---|---|---|
| `:Z` | Relabel for private use (this container only) | Single container accessing the path |
| `:z` | Relabel for shared use (multiple containers) | Multiple containers sharing the same path |
| (none) | No relabelling | Volume mounts (handled automatically) |

`:Z` and `:z` relabel the host directory and everything under it. Never use them on `$HOME`, `/`, or a path other confined services need. `podman-run(1)` warns that relabeling system content can break those services.

**When NOT to use bind mounts:**

- Long-running services in production (use volumes instead).
- When you need Podman to manage permissions (volumes handle rootless UID mapping).
- When portability matters — bind mounts require the host path to exist.

See Module 11 for the rule: **always ask before using bind mounts in production Quadlet units**.


[↑ Back to TOC](#table-of-contents)

## tmpfs Mounts

`tmpfs` mounts provide in-memory, ephemeral writable directories inside a container. They are gone when the container stops — no data persists.

**Use cases:**

- `/tmp` for scratch space (prevents writing to read-only root FS).
- `/var/run` for PID files (nginx, databases write here at startup).
- `/var/cache/nginx` for nginx's cache directory.
- Any directory an app writes to transiently, that you do not want persisted.

```bash
podman run --rm \
  --read-only \
  --tmpfs /tmp \
  --tmpfs /var/run \
  docker.io/library/alpine:latest \
  sh -lc 'touch /tmp/scratch && echo ok'  # /tmp is writable, root FS is not
```

**Size limit on tmpfs:**

```bash
podman run --rm --tmpfs /tmp:size=64m \
  docker.io/library/alpine:latest \
  sh -lc 'df -h /tmp'  # tmpfs with 64 MB limit
```


[↑ Back to TOC](#table-of-contents)

## Inspect Mounts

**View mounts on a running container:**

```bash
podman run -d --name mount1 \
  -v dbdata:/data \
  -v ./mnt-demo:/mnt:Z \
  --tmpfs /tmp \
  docker.io/library/alpine:latest sleep 300  # start container with multiple mounts
```

```bash
podman inspect mount1 --format '{{json .Mounts}}'  # show all mount definitions as JSON
```

**Simpler view:**

```bash
podman inspect mount1 \
  --format '{{range .Mounts}}Type={{.Type}} Source={{.Source}} Dest={{.Destination}} Mode={{.Mode}}{{"\n"}}{{end}}'
```

**Cleanup:**

```bash
podman rm -f mount1  # remove the container
```


[↑ Back to TOC](#table-of-contents)

## Rootless Permission Pitfalls

The most common storage problem in rootless Podman is **permission denied** when a container tries to write to a mounted path.

```mermaid
flowchart TD
    A["Permission denied on mount"] --> B{"What kind of mount?"}
    B -->|"Bind mount"| C{"Who owns the host dir?"}
    C -->|"root"| D["Container (non-root UID) can't write<br/>Fix: podman unshare chown, or use volume"]
    C -->|"your UID"| E{"SELinux enforcing?"}
    E -->|"Yes"| F["Missing :Z label<br/>Fix: add :Z to bind mount flag"]
    E -->|"No"| G["Check image UID — container may run as different UID"]
    B -->|"Named volume"| H{"First use of volume?"}
    H -->|"Yes"| I["Image's VOLUME init may need to run<br/>Let the container start once to initialize"]
    H -->|"No"| J["Check if previous data has wrong UID<br/>Use podman unshare ls -la <mountpoint>"]
```

**Check what UID the container process runs as:**

```bash
podman run --rm docker.io/library/alpine:latest id  # show UID inside container
```

**See the container-side identity, then the host mapping:**

```bash
podman unshare id  # prints uid=0(root) — the container-side view, not your host UID
podman unshare cat /proc/self/uid_map  # host mapping: container UID 0 is your UID
```


[↑ Back to TOC](#table-of-contents)

## podman unshare — Your Permission Debugging Tool

`podman unshare` runs a command inside your **user namespace** — the same UID mapping that container processes use. This lets you see and fix filesystem ownership from the container's perspective.

**See UID mapping:**

```bash
podman unshare id             # shows uid/gid as rootless container sees it
podman unshare cat /proc/self/uid_map  # full UID map table
```

**Inspect a directory as the container sees it:**

```bash
podman unshare ls -la ~/.local/share/containers/storage/volumes/dbdata/_data  # check volume ownership
```

**Fix ownership for a bind-mounted path:**

```bash
podman unshare chown -R 1000:1000 ./mnt-demo  # set ownership inside user namespace
```

Warning: `chown -R` on a large directory takes time. And the numbers `1000:1000` are container UIDs, not host UIDs. Use `podman unshare` to run the command in the correct namespace.

After that `chown`, the files belong to a subordinate UID on the host (for example `100999`), so a plain `rm -rf ./mnt-demo` fails with `Permission denied`. Remove the directory from inside the user namespace:

```bash
podman unshare rm -rf ./mnt-demo  # cleanup of the bind-mount demo directory
```

**Do not blindly `chmod 777`** — this grants access to everyone on the host. Fix the ownership instead.


[↑ Back to TOC](#table-of-contents)

## SELinux Drill (Fedora/RHEL)

SELinux enforces label-based access control independent of Unix permissions. A container process has label `container_t`. Podman labels content it is allowed to read as `container_file_t` (the current default). The older type `svirt_sandbox_file_t` is also allowed by policy. A private `:Z` label is `container_file_t` plus an MCS category pair such as `s0:c123,c456`.

Named volumes are automatically labelled correctly. Bind mounts are not — you must tell Podman to relabel them.

> **Teaching note:** the bind mounts in this drill exist to show SELinux labelling; named volumes are preferred for services.

**Step 1: Try a bind mount WITHOUT labels (expected: fail on SELinux enforcing):**

```bash
mkdir -p ./selinux-test
echo "test" > ./selinux-test/data.txt
getenforce  # Enforcing: the next command is denied. Permissive or Disabled: it succeeds.
podman run --rm -v ./selinux-test:/mnt \
  docker.io/library/alpine:latest cat /mnt/data.txt
```

**Step 2: Fix it with `:Z`:**

```bash
podman run --rm -v ./selinux-test:/mnt:Z \
  docker.io/library/alpine:latest cat /mnt/data.txt  # should work now
```

**Step 3: Check what `:Z` did to the host path's label:**

```bash
ls -laZ ./selinux-test/  # show SELinux context (requires `ls` with -Z flag)
```

The type should now be `container_file_t`, with an MCS category pair (`s0:c…,c…`). That category is what makes `:Z` private to this container. If you still see `svirt_sandbox_file_t`, the policy allows it, but current Podman writes `container_file_t`.

**Step 4: Check for SELinux denial messages:**

```bash
sudo ausearch -m avc -ts recent 2>/dev/null | head -20  # audit log needs root
```

**Cleanup:**

```bash
rm -rf ./selinux-test  # remove test directory
```


[↑ Back to TOC](#table-of-contents)

## Lab: Persistent DB Data

**Goal**: demonstrate that container data survives container replacement when using a named volume.

**Step 1: Create a named volume:**

```bash
podman volume create mariadb-lab  # create persistent volume
```

**Step 2: Start MariaDB with the volume:**

`mariadb:11.8` is a MariaDB long-term support (LTS) series. It is still a moving tag (it follows 11.8.x patch releases). For a lab that is fine. After Module 3, production units pin the digest.

```bash
umask 077
read -rs PASSWORD  # type labpass123 for this lab
printf '%s' "$PASSWORD" > ./lab_db_pass.txt
unset PASSWORD
podman secret create lab_db_pass ./lab_db_pass.txt
rm -f ./lab_db_pass.txt
podman run -d \
  --name mariadb-lab \
  -v mariadb-lab:/var/lib/mysql \
  --secret lab_db_pass \
  -e MARIADB_ROOT_PASSWORD_FILE="/run/secrets/lab_db_pass" \
  docker.io/library/mariadb:11.8  # start MariaDB with persistent volume
```

**Step 3: Wait for the DB to initialise (watch logs):**

```bash
podman logs -f mariadb-lab  # watch logs; wait for "ready for connections"
```

Press Ctrl+C when ready.

**Step 4: Create a test record:**

The server reads the password from the secret file. Do not pass `-p"labpass123"`: that lands in shell history and in the process list. Build a client defaults file inside the container from the mounted secret:

```bash
podman exec mariadb-lab sh -lc 'umask 077; printf "[client]\nuser=root\npassword=%s\n" "$(cat /run/secrets/lab_db_pass)" > /tmp/client.cnf; mariadb --defaults-extra-file=/tmp/client.cnf -e "CREATE DATABASE lab; USE lab; CREATE TABLE test (id INT PRIMARY KEY, name VARCHAR(50)); INSERT INTO test VALUES (1, '\''persistent'\'');"'
```

**Step 5: Remove the container:**

```bash
podman rm -f mariadb-lab  # destroy the container (writable layer gone)
podman volume ls | grep mariadb-lab  # volume still exists!
```

**Step 6: Start a NEW container with the same volume:**

```bash
podman run -d \
  --name mariadb-lab2 \
  -v mariadb-lab:/var/lib/mysql \
  --secret lab_db_pass \
  -e MARIADB_ROOT_PASSWORD_FILE="/run/secrets/lab_db_pass" \
  docker.io/library/mariadb:11.8  # start fresh container with the same volume
podman logs -f mariadb-lab2  # wait for ready
```

**Step 7: Verify the data is still there:**

```bash
podman exec mariadb-lab2 sh -lc 'umask 077; printf "[client]\nuser=root\npassword=%s\n" "$(cat /run/secrets/lab_db_pass)" > /tmp/client.cnf; mariadb --defaults-extra-file=/tmp/client.cnf -e "SELECT * FROM lab.test;"'  # expected: 1 | persistent
```

**Cleanup:**

```bash
podman rm -f mariadb-lab2
podman volume rm mariadb-lab   # DATA LOSS — remove the volume
podman secret rm lab_db_pass
```


[↑ Back to TOC](#table-of-contents)

## Volume Backup and Restore Pattern

Named volumes can be backed up by running a helper container that reads from the volume and writes a tar file.

> **Teaching note:** the `./backups` bind mount only hands the archive to the host. Bind mounts are shown for teaching; keep service data in named volumes.

The previous lab's cleanup already removed `mariadb-lab`. This pattern uses its own volume so you can run it immediately after that lab.

**Backup:**

```bash
podman volume create backup-demo
mkdir -p ./backups
STAMP=$(date +%Y%m%d)
podman run --rm \
  -v backup-demo:/data \
  docker.io/library/alpine:latest \
  sh -lc 'echo course-backup > /data/marker.txt'
podman run --rm \
  -v backup-demo:/data:ro \
  -v ./backups:/backup:Z \
  docker.io/library/alpine:latest \
  tar czf /backup/backup-demo-${STAMP}.tar.gz -C /data .  # :Z so enforcing SELinux allows the write
```

**Restore** (to a fresh volume), using the same date stamp:

```bash
podman volume create backup-demo-restore
podman run --rm \
  -v backup-demo-restore:/data \
  -v ./backups:/backup:Z,ro \
  docker.io/library/alpine:latest \
  tar xzf /backup/backup-demo-${STAMP}.tar.gz -C /data
podman run --rm -v backup-demo-restore:/data:ro docker.io/library/alpine:latest cat /data/marker.txt  # expected: course-backup
podman volume rm backup-demo backup-demo-restore
```

**Module cleanup** (removes everything this module created):

```bash
rm -rf ./backups                     # files written by container root are owned by your UID
podman volume rm -f dbdata           # the demo volume from the first sections (DATA LOSS)
podman unshare rm -rf ./mnt-demo 2>/dev/null || true  # if you skipped the cleanup in the unshare section
podman rmi docker.io/library/mariadb:11.8  # optional: the image is large
```

This is a **logical backup** at the filesystem level. For database-consistent backups, prefer `mysqldump` / `mariadb-dump` over raw volume backups — they handle transactions correctly.


[↑ Back to TOC](#table-of-contents)

## Checkpoint

- You can choose volume vs bind mount vs tmpfs intentionally.
- You can explain when `:Z` is required on Fedora/RHEL.
- You can use `podman unshare` to inspect and fix permission issues.
- You can demonstrate that volume data survives `podman rm`.
- You know the basic backup/restore pattern for volumes.


[↑ Back to TOC](#table-of-contents)

## Quick Quiz

1) Your container writes to `/var/lib/myapp` but you want the data to survive `podman rm`. What do you do?

2) You get `permission denied` reading a bind-mounted directory even though the host permissions look correct. You are on RHEL. What is the likely cause?

3) What does `podman unshare ls -la /path` tell you that a plain `ls -la /path` does not?

4) You use a named volume for your database and later need to move to a new server. Describe the volume backup/restore workflow.

5) `--tmpfs /tmp` and `-v tmpdata:/tmp` both make `/tmp` writable inside the container. What is the key difference?

6) You want a config file to be read-only inside the container and the bind mount path must not be modified. What mount option do you add?


[↑ Back to TOC](#table-of-contents)

## Further Reading

- `podman-volume(1)`: https://docs.podman.io/en/latest/markdown/podman-volume.1.html
- Rootless storage and UID mapping: https://github.com/containers/podman/blob/main/docs/tutorials/rootless_tutorial.md
- SELinux mount labeling for containers (RHEL docs): https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/9/html/using_selinux/assembly_using-selinux-with-containers_using-selinux
- `subuid(5)` and `subgid(5)` (man7): https://man7.org/linux/man-pages/man5/subuid.5.html
- `podman-unshare(1)`: https://docs.podman.io/en/latest/markdown/podman-unshare.1.html


[↑ Back to TOC](#table-of-contents)

---

© 2026 UncleJS — Licensed under [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/)
