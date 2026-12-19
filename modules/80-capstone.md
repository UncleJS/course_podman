# Capstone: Reboot-Safe Local Stack with Secrets, Backups, and Upgrades
[![CC BY-NC-SA 4.0](https://img.shields.io/badge/License-CC%20BY--NC--SA%204.0-lightgrey)](../LICENSE.md)
[![RHEL 10](https://img.shields.io/badge/platform-RHEL%2010-red)](https://access.redhat.com/products/red-hat-enterprise-linux)
[![Podman](https://img.shields.io/badge/Podman-rootless-purple)](https://podman.io)

<a id="table-of-contents"></a>

## Table of Contents

- [Goal](#goal)
- [Reference Stack](#reference-stack)
- [Deliverables](#deliverables)
- [Architecture Overview](#architecture-overview)
- [Build It](#build-it)
  - [Step 1 — Create the DB Root Password Secret](#step-1--create-the-db-root-password-secret)
  - [Step 2 — Install Quadlet Units](#step-2--install-quadlet-units)
  - [Step 3 — Enable Linger (Boot Start Without Login)](#step-3--enable-linger-boot-start-without-login)
  - [Step 4 — Start Services](#step-4--start-services)
  - [Step 5 — Validate](#step-5--validate)
- [First Data (Required)](#first-data-required)
- [Optional: Scheduled Backups](#optional-scheduled-backups)
- [Backup and Restore (Required)](#backup-and-restore-required)
  - [The Backup Lifecycle](#the-backup-lifecycle)
  - [Backup (Manual)](#backup-manual)
  - [Restore (Manual)](#restore-manual)
  - [Testing Restore on a Clean Volume (Advanced)](#testing-restore-on-a-clean-volume-advanced)
- [Upgrade and Rollback (Required)](#upgrade-and-rollback-required)
  - [The Upgrade/Rollback Lifecycle](#the-upgraderollback-lifecycle)
  - [Record Current Image Digests (Before Any Upgrade)](#record-current-image-digests-before-any-upgrade)
  - [Pin by Digest in Quadlet Units](#pin-by-digest-in-quadlet-units)
  - [Rollback](#rollback)
- [Password Rotation (Required)](#password-rotation-required)
  - [Rotation Flow](#rotation-flow)
  - [Step 1 — Create New Secret](#step-1--create-new-secret)
  - [Step 2 — Change the Password in MariaDB (While Old One Is Still Active)](#step-2--change-the-password-in-mariadb-while-old-one-is-still-active)
  - [Step 3 — Update Both Quadlet Units to Reference the New Secret](#step-3--update-both-quadlet-units-to-reference-the-new-secret)
  - [Step 4 — Reload and Restart](#step-4--reload-and-restart)
  - [Step 5 — Verify Login with New Secret](#step-5--verify-login-with-new-secret)
  - [Step 6 — Remove Old Secret Only After Verification](#step-6--remove-old-secret-only-after-verification)
- [Operations Runbook](#operations-runbook)
- [Notes](#notes)
- [Checkpoint](#checkpoint)
- [Quick Quiz](#quick-quiz)
- [Further Reading](#further-reading)

This capstone focuses on **operational excellence**, not app development. You have all the individual skills — now wire them together into a production-grade pattern.

---


[↑ Back to TOC](#table-of-contents)

## Goal

Run a small stack as rootless systemd user services (Quadlet-first) that:

- survives reboot without manual intervention
- keeps state in named volumes (never in container layers)
- uses secrets as mounted files (never as environment variables)
- has a tested backup + restore flow
- has an upgrade + rollback flow using digest-pinned images

**Success criteria:**

- After a full system reboot, both services come back automatically.
- You can produce a backup file and prove you can restore it to a clean volume.
- You can upgrade MariaDB and Adminer versions with a documented rollback to previous digests.
- DB has **no published host ports**.


[↑ Back to TOC](#table-of-contents)

## Reference Stack

- **DB**: MariaDB 11.8 (LTS) — stateful, password-protected, no published ports
- **UI**: Adminer — web DB admin, published to localhost only

This gives you a realistic stateful service without writing any application code. Every pattern here applies directly to production app stacks.


[↑ Back to TOC](#table-of-contents)

## Deliverables

At the end of this capstone you should have:

**Quadlet unit files (in `~/.config/containers/systemd/`):**
- `capnet.network` — private bridge, DNS enabled, internal
- `mariadb-data.volume` — persistent DB volume
- `cap-backups.volume` — backup output volume
- `cap-mariadb.container` — DB service, digest-pinned
- `cap-adminer.container` — UI service, digest-pinned
- `cap-backup.container` — backup job container (required; only the timer is optional)

**Written runbook covering:**
- First deploy procedure
- DB password rotation
- Manual backup + restore
- Upgrade procedure (change digest → reload → restart)
- Rollback procedure (restore previous digest → reload → restart)


[↑ Back to TOC](#table-of-contents)

## Architecture Overview

```mermaid
flowchart TD
    subgraph "Host OS (rootless user)"
        subgraph "systemd --user"
            QN["capnet.network<br/>(Quadlet .network unit)"]
            QV["mariadb-data.volume<br/>(Quadlet .volume unit)"]
            QBV["cap-backups.volume<br/>(Quadlet .volume unit)"]
            QDB["cap-mariadb.container<br/>(Quadlet .container unit)"]
            QUI["cap-adminer.container<br/>(Quadlet .container unit)"]
        end
        subgraph "capnet (--internal bridge)"
            DB["MariaDB<br/>alias: db<br/>no host port"]
            UI["Adminer<br/>port 127.0.0.1:10122:8080"]
        end
        SEC["Podman Secret<br/>mariadb_root_password"]
        VOL["Volume: mariadb_data"]
        BVOL["Volume: cap_backups"]
    end
    BROWSER["Browser<br/>http://127.0.0.1:10122/"] -->|"port 10122"| UI
    UI -->|"SQL via DNS alias 'db'"| DB
    DB --- VOL
    SEC -->|"mounted as file<br/>/run/secrets/..."| DB
    QN --> DB
    QN --> UI
    QV --> VOL
    QBV --> BVOL
    QDB --> DB
    QUI --> UI
```

Key design decisions:
- The `capnet` network is `--internal`: DB cannot make outbound connections.
- The DB secret is a **Podman secret** mounted as a file — never passed as an env var.
- Both containers are managed by systemd with `WantedBy=default.target` for boot start.
- Adminer does not mount the secret. You type the password in the browser.
- The shipped units start on tags. The upgrade section records digests with `podman image inspect` and pins `Image=` before you change anything.


[↑ Back to TOC](#table-of-contents)

## Build It

Use the provided example units:

- `examples/quadlet/capnet.network`
- `examples/quadlet/mariadb-data.volume`
- `examples/quadlet/cap-backups.volume`
- `examples/quadlet/cap-mariadb.container`
- `examples/quadlet/cap-adminer.container`
- `examples/quadlet/cap-backup.container`

### Step 1 — Create the DB Root Password Secret

Choose a password without quotes or newlines to avoid shell/SQL escaping issues.

```bash
read -s -p 'MariaDB root password: ' P  # prompt for password input
printf '\n'  # print newline after silent input
printf '%s' "$P" | podman secret create mariadb_root_password -  # create secret from stdin
unset P  # clear password from shell memory
```

Verify the secret exists (value is never shown):

```bash
podman secret ls  # list secrets
```

### Step 2 — Install Quadlet Units

Install all six units as one application named `capstone`. `podman quadlet install` takes one Quadlet file (plus non-Quadlet extras) or a whole directory, so stage the six units in a temporary directory and install that. Podman copies them to `~/.config/containers/systemd/capstone/` and runs `systemctl --user daemon-reload`:

```bash
stage=$(mktemp -d)
cp examples/quadlet/capnet.network \
   examples/quadlet/mariadb-data.volume \
   examples/quadlet/cap-backups.volume \
   examples/quadlet/cap-mariadb.container \
   examples/quadlet/cap-adminer.container \
   examples/quadlet/cap-backup.container "$stage"/
podman quadlet install --application capstone "$stage"   # a directory needs --application
rm -rf "$stage"
podman quadlet list   # six units with APPLICATION capstone
```

To change a unit later, edit the file in the repo and reinstall it with `podman quadlet install --replace --application capstone <file>`, or edit the installed copy under `~/.config/containers/systemd/capstone/` and run `systemctl --user daemon-reload`.

Manual way (Podman 5.5 and older, or if you prefer it):

```bash
mkdir -p ~/.config/containers/systemd  # create Quadlet unit directory
cp examples/quadlet/capnet.network examples/quadlet/mariadb-data.volume \
   examples/quadlet/cap-backups.volume examples/quadlet/cap-mariadb.container \
   examples/quadlet/cap-adminer.container examples/quadlet/cap-backup.container \
   ~/.config/containers/systemd/
systemctl --user daemon-reload
```

> **Podman 5.x:** `podman quadlet install` exists from 5.6. See [Module 11](11-quadlet.md#installing-units-podman-quadlet-or-cp) and [Appendix 95](95-podman-6-changes.md).

### Step 3 — Enable Linger (Boot Start Without Login)

```bash
sudo loginctl enable-linger "$USER"  # allow user services to start at boot without a login session
```

Verify:

```bash
loginctl show-user "$USER" | grep Linger  # should show Linger=yes
```

### Step 4 — Start Services

```bash
systemctl --user start cap-mariadb.service  # returns once the DB health check passes
systemctl --user start cap-adminer.service  # start UI
```

`cap-mariadb.container` sets `HealthCmd=healthcheck.sh --connect --innodb_initialized` and `Notify=healthy`. systemd keeps `cap-mariadb.service` in `activating` until the first health check passes, so the first `start` can take a minute while MariaDB initialises a new data directory. Units with `After=cap-mariadb.container` (the backup job) wait for a usable database, not just a started process. `TimeoutStartSec=900` gives a slow first start room.

### Step 5 — Validate

Check service status:

```bash
systemctl --user status cap-mariadb.service  # DB status
systemctl --user status cap-adminer.service  # UI status
```

Adminer should be available at `http://127.0.0.1:10122/`

Verify DB has **no published host ports**:

```bash
podman port cap-mariadb || true  # expected: no output (no published ports)
```

Check the health state, then test connectivity inside the stack:

```bash
podman healthcheck run cap-mariadb && echo healthy   # exit 0 = healthy

podman run --rm --network capnet --secret mariadb_root_password \
  docker.io/library/mariadb:11.8 sh -lc \
  'umask 077; printf "[client]\nuser=root\npassword=%s\n" "$(cat /run/secrets/mariadb_root_password)" > /tmp/client.cnf; mariadb --defaults-extra-file=/tmp/client.cnf -h db -u root -e "SHOW DATABASES;"'  # verify DB is reachable by DNS alias
```

Expected: list of databases including `information_schema`.

The MariaDB 11.x images ship the clients only under their `mariadb*` names (`mariadb`, `mariadb-admin`, `mariadb-dump`). The old `mysql`, `mysqladmin` and `mysqldump` names do not exist in `mariadb:11.8`, so `sh: mysql: not found` means you copied an old command.


[↑ Back to TOC](#table-of-contents)

## First Data (Required)

Create test data so you have something meaningful to back up and restore.

```bash
podman run --rm --network capnet --secret mariadb_root_password \
  docker.io/library/mariadb:11.8 sh -lc \
  'umask 077; printf "[client]\nuser=root\npassword=%s\n" "$(cat /run/secrets/mariadb_root_password)" > /tmp/client.cnf; \
   mariadb --defaults-extra-file=/tmp/client.cnf -h db -u root -e "
     CREATE DATABASE IF NOT EXISTS cap;
     CREATE TABLE IF NOT EXISTS cap.t1 (id INT PRIMARY KEY, label VARCHAR(80));
     INSERT IGNORE INTO cap.t1 VALUES (1, '"'"'first row'"'"');
     INSERT IGNORE INTO cap.t1 VALUES (2, '"'"'second row'"'"');
     SELECT * FROM cap.t1;
   "'  # create and populate test table
```

Expected: a two-row result set.


[↑ Back to TOC](#table-of-contents)

## Optional: Scheduled Backups

The backup **container** unit is installed in Build It. Only the timer is optional. A hand-written timer under `~/.config/systemd/user/` is a normal unit, so `systemctl enable` is correct for it. Quadlet container units are not enabled that way.

```bash
mkdir -p ~/.config/systemd/user
cp examples/systemd-user/cap-backup.timer ~/.config/systemd/user/
systemctl --user daemon-reload
systemctl --user enable --now cap-backup.timer
```

Run the required backup section once before you trust the timer. The timer runs daily; edit `OnCalendar=` to change that.


[↑ Back to TOC](#table-of-contents)

## Backup and Restore (Required)

### The Backup Lifecycle

```mermaid
flowchart LR
    DB["MariaDB<br/>(cap-mariadb)"] -->|"mariadb-dump via capnet"| BJ["Backup Job Container<br/>(cap-backup.service)"]
    BJ -->|"writes all-<timestamp>.sql"| BV["cap-backups volume"]
    BV -->|"copy out for offsite"| HOST["Host filesystem<br/>(optional export)"]
    HOST -->|"restore on disaster"| DB2["Fresh MariaDB<br/>container"]
```

### Backup (Manual)

Trigger a backup immediately:

```bash
systemctl --user start cap-backup.service  # run backup job
systemctl --user status cap-backup.service  # oneshot success is "inactive (dead)" with exit status 0
```

`inactive (dead)` after a successful oneshot is success. `RemainAfterExit` is unset so the timer can start the job again. A failed dump shows a non-zero exit in that status.

Find the newest backup file:

```bash
podman run --rm -v cap_backups:/backups docker.io/library/alpine:latest sh -lc 'ls -1t /backups | head -5'  # list newest backup files
```

Export a backup file to the host (optional). The dump holds every row of your data, so keep it private: write it under your home directory with `umask 077` (mode `0600`), not to a shared `/tmp`:

```bash
umask 077                                  # new files: owner read/write only
mkdir -p ~/cap-backups
BACKUP_FILE="all-$(date -u +%Y%m%dT%H%M%SZ).sql"  # UTC timestamp, same style as the backup job
podman run --rm -v cap_backups:/backups docker.io/library/alpine:latest \
  sh -lc 'cat "/backups/$(ls -1t /backups | head -1)"' > ~/cap-backups/"${BACKUP_FILE}"  # export newest backup
ls -l ~/cap-backups/"${BACKUP_FILE}"       # -rw------- expected
```

Run the `umask` in a subshell or a new terminal if you do not want it for the rest of your session.

### Restore (Manual)

Pick the backup file name from the list above, then restore:

```bash
BACKUP_FILE=all-<timestamp>.sql  # replace with actual filename

podman run --rm --network capnet -v cap_backups:/backups --secret mariadb_root_password \
  docker.io/library/mariadb:11.8 sh -lc \
  'umask 077; printf "[client]\nuser=root\npassword=%s\n" "$(cat /run/secrets/mariadb_root_password)" > /tmp/client.cnf; \
   mariadb --defaults-extra-file=/tmp/client.cnf -h db -u root < "/backups/'"$BACKUP_FILE"'"'  # restore from backup file
```

Verify the data is present after restore:

```bash
podman run --rm --network capnet --secret mariadb_root_password \
  docker.io/library/mariadb:11.8 sh -lc \
  'umask 077; printf "[client]\nuser=root\npassword=%s\n" "$(cat /run/secrets/mariadb_root_password)" > /tmp/client.cnf; \
   mariadb --defaults-extra-file=/tmp/client.cnf -h db -u root -e "SELECT * FROM cap.t1;"'  # verify restored data
```

### Testing Restore on a Clean Volume (Advanced)

For a true restore test, create a fresh volume, start a temporary DB on it, restore the backup, verify the data, then discard the test volume:

```bash
podman volume create cap-restore-test  # create a clean volume for restore testing

# Start a temporary DB on the clean volume
podman run -d --name test-db --network capnet \
  -v cap-restore-test:/var/lib/mysql \
  --secret mariadb_root_password \
  -e MARIADB_ROOT_PASSWORD_FILE=/run/secrets/mariadb_root_password \
  docker.io/library/mariadb:11.8  # start temporary test DB

podman run --rm --network capnet --secret mariadb_root_password \
  docker.io/library/mariadb:11.8 sh -lc '
    umask 077
    printf "[client]\nuser=root\npassword=%s\n" "$(cat /run/secrets/mariadb_root_password)" > /tmp/client.cnf
    for i in $(seq 1 60); do
      mariadb-admin --defaults-extra-file=/tmp/client.cnf ping -h test-db --silent && exit 0
      sleep 2
    done
    echo "test-db did not accept connections" >&2
    exit 1
  '

# Restore the backup into test-db
BACKUP_FILE=all-<timestamp>.sql
podman run --rm --network capnet -v cap_backups:/backups --secret mariadb_root_password \
  docker.io/library/mariadb:11.8 sh -lc \
  'umask 077; printf "[client]\nuser=root\npassword=%s\n" "$(cat /run/secrets/mariadb_root_password)" > /tmp/client.cnf; \
   mariadb --defaults-extra-file=/tmp/client.cnf -h test-db -u root < "/backups/'"$BACKUP_FILE"'"'  # restore into test DB

# Verify
podman run --rm --network capnet --secret mariadb_root_password \
  docker.io/library/mariadb:11.8 sh -lc \
  'umask 077; printf "[client]\nuser=root\npassword=%s\n" "$(cat /run/secrets/mariadb_root_password)" > /tmp/client.cnf; \
   mariadb --defaults-extra-file=/tmp/client.cnf -h test-db -u root -e "SELECT * FROM cap.t1;"'  # verify test DB data

# Cleanup test resources
podman rm -f test-db  # remove test container
podman volume rm cap-restore-test  # remove test volume
```

This pattern is called **restore-to-alternate** and proves your backup is actually usable before you ever need it in production.


[↑ Back to TOC](#table-of-contents)

## Upgrade and Rollback (Required)

### The Upgrade/Rollback Lifecycle

```mermaid
flowchart TD
    A(["Current: digest v1"]) --> B["Record current digest<br/>podman image inspect Digest"]
    B --> C["Pull new image<br/>podman pull mariadb:11.8"]
    C --> D["Get new digest<br/>podman images --digests"]
    D --> E["Edit .container unit<br/>Image=...@sha256:newdigest"]
    E --> F["daemon-reload + restart"]
    F --> G{"Service healthy?"}
    G -->|"Yes"| H(["Upgrade complete"])
    G -->|"No"| I["Edit .container unit<br/>Image=...@sha256:olddigest"]
    I --> J["daemon-reload + restart"]
    J --> K(["Rollback complete"])
```

### Record Current Image Digests (Before Any Upgrade)

Record, for each image, the digest you will pin and the image ID the running container uses:

```bash
mkdir -p ~/cap-runbook
DB_DIGEST=$(podman image inspect docker.io/library/mariadb:11.8 --format '{{.Digest}}')
UI_DIGEST=$(podman image inspect docker.io/library/adminer:5 --format '{{.Digest}}')
DB_ID=$(podman inspect cap-mariadb --format '{{.Image}}')
UI_ID=$(podman inspect cap-adminer --format '{{.Image}}')
printf 'mariadb %s %s\nadminer %s %s\n' "$DB_DIGEST" "$DB_ID" "$UI_DIGEST" "$UI_ID" \
  | tee ~/cap-runbook/digests-$(date -u +%Y%m%dT%H%M%SZ).txt
```

`{{.Digest}}` already includes the `sha256:` prefix. Do this before you change the tag.

Which digest is which: for a multi-architecture image, `podman image inspect --format '{{.Digest}}'` gives the digest of the image index (the tag points at it), while `podman inspect <container> --format '{{.ImageDigest}}'` gives the digest of the single-platform manifest that was pulled. Both appear in `{{.RepoDigests}}` and both can be pinned, but they are different strings. Compare like with like. The image ID (`{{.Image}}` on the container, `{{.Id}}` on the image) is the simplest thing to compare.

### Pin by Digest in Quadlet Units

In your `.container` files, replace tag-based references with digest-pinned ones:

```ini
# Before (mutable tag — can change without warning)
Image=docker.io/library/mariadb:11

# After. Paste {{.Digest}} once. It already starts with sha256:.
Image=docker.io/library/mariadb@sha256:<hex>
```

Same change in `cap-adminer.container` for `docker.io/library/adminer`.

Then apply:

```bash
systemctl --user daemon-reload                # regenerate units after edits
systemctl --user restart cap-mariadb.service  # restart DB with new image
systemctl --user restart cap-adminer.service  # restart UI with new image
```

### Rollback

Simply restore the old digest values in the `.container` files and repeat the same two commands:

```bash
# Edit unit files to restore previous digests, then:
systemctl --user daemon-reload
systemctl --user restart cap-mariadb.service
systemctl --user restart cap-adminer.service
```

Verify the rollback on the running container, not on the tag:

```bash
podman inspect cap-mariadb --format '{{.ImageName}}'  # the pinned reference: ...mariadb@sha256:<old digest>
podman inspect cap-mariadb --format '{{.Image}}'      # image ID: must equal the DB_ID you saved
cat ~/cap-runbook/digests-*.txt                       # the values from before the upgrade
```

`podman image inspect docker.io/library/mariadb:11.8` is no proof: it describes whatever the tag points at now, not the image the container runs.


[↑ Back to TOC](#table-of-contents)

## Password Rotation (Required)

Password rotation is a two-phase operation: you change the password in the DB engine first, then update the secret reference, then restart the service. Never delete the old secret until the new one is proven.

### Rotation Flow

```mermaid
flowchart TD
    A(["Start rotation"]) --> B["Create new secret<br/>mariadb_root_password_v2"]
    B --> C["Run ALTER USER inside DB<br/>(uses both old and new secrets)"]
    C --> D["Update .container unit<br/>Secret=mariadb_root_password_v2"]
    D --> E["daemon-reload + restart MariaDB"]
    E --> F{"Login with new secret<br/>works?"}
    F -->|"Yes"| G["Update backup unit Secret=<br/>then secret rm mariadb_root_password"]
    F -->|"No"| H["Restore old secret reference<br/>daemon-reload + restart"]
    G --> I(["Rotation complete"])
    H --> J(["Rollback to old password"])
```

### Step 1 — Create New Secret

```bash
read -s -p 'New MariaDB root password: ' P  # prompt for new password
printf '\n'  # print newline
printf '%s' "$P" | podman secret create mariadb_root_password_v2 -  # create new versioned secret
unset P  # clear from memory
```

### Step 2 — Change the Password in MariaDB (While Old One Is Still Active)

The official image creates two root accounts, `root@'%'` (network logins such as `-h db`) and `root@localhost` (logins inside the DB container). Change both, or the old password keeps working for one of them.

```bash
podman run --rm --network capnet \
  --secret mariadb_root_password \
  --secret mariadb_root_password_v2 \
  docker.io/library/mariadb:11.8 sh -lc '
    umask 077
    printf "[client]\nuser=root\npassword=%s\n" "$(cat /run/secrets/mariadb_root_password)" > /tmp/client.cnf
    new=$(cat /run/secrets/mariadb_root_password_v2)
    mariadb --defaults-extra-file=/tmp/client.cnf -h db <<EOF
SET PASSWORD FOR "root"@"%" = PASSWORD("$new");
SET PASSWORD FOR "root"@"localhost" = PASSWORD("$new");
EOF
  '  # change both root passwords; SQL goes in on stdin
```

The old password reaches `mariadb` through the `client.cnf` file and the SQL with the new password through standard input (a here-document). Neither appears on a command line, so neither shows up in `ps` or `/proc/<pid>/cmdline`. Do not use `-p<password>` or `-e "... IDENTIFIED BY ..."` for this. `SET PASSWORD` takes effect at once; `FLUSH PRIVILEGES` is not needed.

### Step 3 — Update Both Quadlet Units to Reference the New Secret

Edit `Secret=` in `cap-mariadb.container` and in `cap-backup.container` before you delete the old secret. The backup job still mounts `mariadb_root_password` until you change it.

```ini
# Old
Secret=mariadb_root_password

# New
Secret=mariadb_root_password_v2
```

### Step 4 — Reload and Restart

```bash
systemctl --user daemon-reload                # reload unit changes
systemctl --user restart cap-mariadb.service  # restart with new secret
```

The backup unit picks up `Secret=` on its next start. It is a oneshot, so you do not restart it now.

### Step 5 — Verify Login with New Secret

```bash
podman run --rm --network capnet --secret mariadb_root_password_v2 \
  docker.io/library/mariadb:11.8 sh -lc \
  'umask 077; printf "[client]\nuser=root\npassword=%s\n" "$(cat /run/secrets/mariadb_root_password_v2)" > /tmp/client.cnf; \
   mariadb --defaults-extra-file=/tmp/client.cnf -h db -u root -e "SELECT 1;"'  # verify new password works
```

### Step 6 — Remove Old Secret Only After Verification

```bash
podman secret rm mariadb_root_password  # remove old secret after confirmed rotation
```


[↑ Back to TOC](#table-of-contents)

## Operations Runbook

Keep this as a living document for your stack. A runbook that is never tested is not a runbook.

| Operation | Commands | Validation |
|-----------|----------|------------|
| **First deploy** | `podman quadlet install --application capstone ...` (or copy units + `systemctl --user daemon-reload`), `systemctl --user start` | `systemctl --user status`, `curl 127.0.0.1:10122` |
| **After reboot** | Automatic (linger + `WantedBy=default.target`) | `systemctl --user status`, check data |
| **Tail logs** | `journalctl --user -fu cap-mariadb.service` | — |
| **Manual backup** | `systemctl --user start cap-backup.service` | `ls` in `cap_backups` volume |
| **Restore backup** | See "Restore" section | `SELECT *` to confirm row count |
| **Upgrade image** | Edit digest in unit, `systemctl --user daemon-reload`, `systemctl --user restart` | `podman inspect cap-mariadb --format '{{.ImageName}} {{.Image}}'` |
| **Rollback image** | Restore old digest, `systemctl --user daemon-reload`, `systemctl --user restart` | container image ID equals the saved ID |
| **Rotate password** | 6-step rotation procedure above | `mariadb -u root` with new secret |
| **Full teardown** | `systemctl --user stop` the services, `podman quadlet rm --recursive capstone`, then `podman volume rm mariadb_data cap_backups` and `podman secret rm` (data loss) | `podman quadlet list`, `podman volume ls` |


[↑ Back to TOC](#table-of-contents)

## Notes

- Password rotation often implies updating both the Podman secret and the DB user credentials in the correct order.
- Keep the old password available until the new one is verified.
- `WantedBy=default.target` (set in the `[Install]` section of `.container` units) is what causes systemd to auto-start the service on boot.
- The backup container uses `mariadb-dump` — it is a logical backup (SQL text). It is suitable for small-to-medium databases. For large databases, consider volume-level snapshots.
- Always test restore on a **separate volume** before you need it in an emergency.


[↑ Back to TOC](#table-of-contents)

## Checkpoint

You have completed the capstone when:

- [ ] `systemctl --user status cap-mariadb.service` shows `active (running)` after a reboot.
- [ ] `podman port cap-mariadb` returns nothing (no published host ports).
- [ ] You can produce a `.sql` backup file and restore it to a clean volume successfully.
- [ ] You can upgrade the MariaDB digest, verify the service works, and roll back to the previous digest.
- [ ] You have completed a full password rotation and confirmed login with the new password.


[↑ Back to TOC](#table-of-contents)

## Quick Quiz

1. Why is it important to test restore, not just backup?

2. What is the operational advantage of deploying by digest rather than by tag?

3. Why must you change the password inside MariaDB *before* updating the Quadlet unit during rotation?

4. What would happen if you deleted the old secret before verifying the new password works?

5. A teammate says "I'll back up the volume directory directly using `cp -r`." What problem might arise with this approach for a running database?


[↑ Back to TOC](#table-of-contents)

## Further Reading

- `podman-secret(1)`: https://docs.podman.io/en/latest/markdown/podman-secret.1.html
- Quadlet and Podman systemd integration: https://docs.podman.io/en/latest/markdown/podman-systemd.unit.5.html (Podman 6 per-type pages: `podman-container.unit(5)`, `podman-network.unit(5)`, `podman-volume.unit(5)`)
- `podman-quadlet-install(1)`: https://docs.podman.io/en/latest/markdown/podman-quadlet-install.1.html
- MariaDB logical backup (`mariadb-dump`): https://mariadb.com/kb/en/mariadb-dump/
- Adminer project docs: https://www.adminer.org/
- systemd timers: https://www.freedesktop.org/software/systemd/man/latest/systemd.timer.html
- `loginctl enable-linger`: https://www.freedesktop.org/software/systemd/man/latest/loginctl.html


[↑ Back to TOC](#table-of-contents)

---

© 2026 UncleJS — Licensed under [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/)
