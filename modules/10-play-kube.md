# Module 10: `podman kube play`
[![CC BY-NC-SA 4.0](https://img.shields.io/badge/License-CC%20BY--NC--SA%204.0-lightgrey)](../LICENSE.md)
[![RHEL 10](https://img.shields.io/badge/platform-RHEL%2010-red)](https://access.redhat.com/products/red-hat-enterprise-linux)
[![Podman](https://img.shields.io/badge/Podman-rootless-purple)](https://podman.io)

<a id="table-of-contents"></a>

## Table of Contents

- [Learning Goals](#learning-goals)
- [What Is `podman kube play`?](#what-is-podman-kube-play)
- [What YAML Resources Are Supported?](#what-yaml-resources-are-supported)
- [The YAML-to-Podman Mapping](#the-yaml-to-podman-mapping)
- [Lab: Run a Pod from YAML](#lab-run-a-pod-from-yaml)
- [Examining the Generated Resources](#examining-the-generated-resources)
- [Generating YAML from Existing Containers](#generating-yaml-from-existing-containers)
- [Production Note: Quadlet `.kube` Units](#production-note-quadlet-kube-units)
- [Secrets Note — Base64 Is Not Encryption](#secrets-note--base64-is-not-encryption)
- [Limitations To Know](#limitations-to-know)
- [Teardown — Always Use `podman kube down`](#teardown--always-use-podman-kube-down)
- [Checkpoint](#checkpoint)
- [Quick Quiz](#quick-quiz)
- [Further Reading](#further-reading)

---

`podman kube play` lets you run a subset of Kubernetes YAML locally — without a Kubernetes cluster. It is the bridge between Podman primitives and the Kubernetes resource model.

The command used to be spelled `podman play kube`, and its reverse `podman generate kube`. Both old spellings still work in Podman 6.1 as aliases, but the documentation and this course use `podman kube play`, `podman kube generate` and `podman kube down`.

[↑ Back to TOC](#table-of-contents)

---

## Learning Goals

By the end of this module you will be able to:

- Explain what `podman kube play` does and what it cannot do.
- Run a Pod from Kubernetes YAML locally.
- Understand the mapping between YAML fields and Podman objects.
- Generate YAML from an existing Podman pod.
- Use a Quadlet `.kube` unit to manage a YAML-defined pod with systemd.
- Explain why base64 in YAML `Secret` objects is not encryption.
- Tear down YAML-created resources cleanly.

[↑ Back to TOC](#table-of-contents)

---

## What Is `podman kube play`?

`podman kube play` reads a Kubernetes YAML file and creates the corresponding Podman objects:

- A `Pod` YAML spec → a Podman pod with its containers.
- A `Deployment` YAML spec → **one** Podman pod named `<deployment>-pod`, built from the pod template. With `replicas` above 1, Podman prints `Limiting replica count to 1, more than one replica is not supported by Podman`. There is no Deployment controller.
- A `PersistentVolumeClaim` YAML spec → a Podman named volume.
- A `ConfigMap` YAML spec → environment variables or mounted files.
- A `Secret` YAML spec → mounted files (with important caveats — see below).

```mermaid
sequenceDiagram
    participant U as "User"
    participant P as "podman kube play"
    participant Y as "webpod.yaml"
    participant PO as "Podman Pod"
    participant C as "Container(s)"

    U->>P: "podman kube play webpod.yaml"
    P->>Y: "Parse YAML"
    Y-->>P: "Pod spec + containers"
    P->>PO: "podman pod create<br/>with published ports"
    P->>C: "podman run --pod ...<br/>for each container"
    C-->>U: "Pod running"

    U->>P: "podman kube down webpod.yaml"
    P->>Y: "Parse resource names"
    P->>C: "stop + remove containers"
    P->>PO: "podman pod rm"
```

The key value proposition: **YAML is a repeatable, reviewable definition**. You can commit it to git, share it with your team, and re-run it identically on any machine with Podman — no `docker-compose.yml` required.

[↑ Back to TOC](#table-of-contents)

---

## What YAML Resources Are Supported?

Podman's `kube play` supports a practical subset of the Kubernetes API, not the full API surface.

| Resource kind | Support level | Notes |
|---|---|---|
| `Pod` | Full | The primary use case |
| `Deployment` | Partial | Creates one pod from the template (`replicas` above 1 is reduced to 1); no rolling update controller |
| `PersistentVolumeClaim` | Yes | Creates a named volume |
| `ConfigMap` | Yes | Env vars or mounted files |
| `Secret` | Yes (with caveats) | See secrets section below |
| `Service` | No | No load balancer or ClusterIP |
| `Ingress` | No | No ingress controller |
| `StatefulSet` | No | Use Quadlet for stateful services |
| `Job` | Created once | No Job controller; the container runs and exits |
| `DaemonSet` | Created once | No per-node controller; one pod, not one per node |

> **Rule of thumb:** Use `kube play` for `Pod` specs. Anything more complex — use Quadlet (Module 11) or your CI/CD tooling.

[↑ Back to TOC](#table-of-contents)

---

## The YAML-to-Podman Mapping

Understanding the mapping prevents surprises when you inspect resources after `kube play`.

| Kubernetes YAML field | Maps to Podman |
|---|---|
| `metadata.name` of Pod | Pod name and container name prefix |
| `spec.containers[].image` | Image used for `podman run` |
| `spec.containers[].ports[].containerPort` | Not published automatically (use `hostPort`) |
| `spec.containers[].ports[].hostPort` (+ optional `hostIP`) | Published port (`-p hostIP:hostPort:containerPort`). The course YAML sets `hostIP: 127.0.0.1`. Podman 6.1 rejects a YAML that uses the same `hostPort` twice |
| `spec.containers[].livenessProbe` | Podman healthcheck (`--health-cmd`) |
| `spec.volumes[].name` + `persistentVolumeClaim` | Named volume |
| `spec.volumes[].name` + `configMap` | ConfigMap data mounted as files |
| `spec.containers[].env` | Environment variables |
| `spec.containers[].command` + `args` | Override entrypoint/cmd |
| `spec.containers[].resources.limits` | `--memory`, `--cpus` limits |
| `spec.containers[].securityContext.runAsUser` | `--user` |
| `spec.containers[].securityContext.readOnlyRootFilesystem` | `--read-only` |

[↑ Back to TOC](#table-of-contents)

---

## Lab: Run a Pod from YAML

Use the example file included in this course:

**File:** `examples/kube/webpod.yaml`

**Step 1 — Examine the YAML first**

```bash
cat examples/kube/webpod.yaml  # read the pod spec before running it
```

Take a moment to understand the structure: the pod name, container name, image, and any published ports.

**Step 2 — Apply the YAML**

```bash
podman kube play examples/kube/webpod.yaml  # create resources from YAML
```

You will see the IDs of what was created, not the names:

```text
Pod:
43a7ee6451f8e33c5e337f4ac655e5e154cd7564f5a90df4c90a4a3ecab9f44b
Container:
6ed9134a7408e5e71b93d2ea9d478710063dd196dd0bd39a196f8917ee822e5f
```

Your IDs will differ. Unless the YAML names a network, `kube play` attaches the pod to a bridge network called `podman-default-kube-network`, which Podman creates on first use.

**Step 3 — Inspect the created resources**

```bash
podman pod ps  # list pods — should show webpod
podman ps --pod  # list containers showing pod membership
podman pod inspect webpod  # detailed pod info
```

Notice that the resources are named based on the YAML `metadata.name` field.

**Step 4 — Verify the service**

```bash
# Published ports belong to the pod's infra container; every member shows them
podman ps --pod --filter pod=webpod --format '{{.Names}}  {{.Ports}}'
podman port webpod-nginx  # 80/tcp -> 127.0.0.1:10120
```

The infra container is named after the pod ID (for example `43a7ee6451f8-infra`), not `webpod-infra`, so look it up with `podman pod inspect webpod --format '{{.InfraContainerID}}'` if you need it.

Then test it from the host:

```bash
curl -sS http://127.0.0.1:10120/ | head -5  # nginx welcome page
```

**Step 5 — Tear down cleanly**

```bash
podman kube down examples/kube/webpod.yaml  # tear down all resources created by this YAML
```

Verify cleanup:

```bash
podman pod ps  # should be empty (or not show webpod)
podman ps -a --pod  # verify containers are gone
```

> **Important:** Always use `podman kube down <yaml>` to tear down resources created by `kube play`. It reads the YAML to determine what to remove and handles cleanup in the correct order. Using `podman pod rm` directly works too, but you risk missing volumes or other resources.

[↑ Back to TOC](#table-of-contents)

---

## Examining the Generated Resources

After `kube play`, you can inspect every generated object:

```bash
# Inspect the pod
podman pod inspect webpod | less  # detailed pod state

# Inspect a specific container (name pattern: podname-containername)
podman inspect webpod-nginx  # container details

# Check logs
podman logs webpod-nginx  # container logs

# Check events for what happened during creation
podman events --filter pod=webpod  # events for this pod
```

[↑ Back to TOC](#table-of-contents)

---

## Generating YAML from Existing Containers

`podman kube generate` (old spelling: `podman generate kube`) does the reverse: it takes a pod or container and produces Kubernetes YAML.

```bash
# Create a pod manually
podman pod create --name demo-pod -p 127.0.0.1:10127:80  # create a pod to export
podman run -d --pod demo-pod --name demo-nginx \
  --health-cmd "bash -c 'echo > /dev/tcp/127.0.0.1/80'" --health-interval 30s \
  docker.io/library/nginx:stable  # add nginx with a healthcheck

# Export it to YAML
podman kube generate demo-pod  # generate Kubernetes YAML from the pod
podman kube generate demo-pod > demo-pod.yaml  # save it to a file

# Inspect the generated YAML
cat demo-pod.yaml  # read the generated spec

# Clean up
podman pod rm -f demo-pod  # remove the pod
```

This workflow is useful for:

- Capturing a working local setup as YAML for repeatability.
- Providing a starting point for Kubernetes manifests.
- Documenting your stack in a structured format.

> **Changed in Podman 6:** since 6.1, `podman kube generate` writes a container healthcheck as a `livenessProbe` (an `exec` probe with the same command and interval), so a generated YAML keeps the healthcheck when you `kube play` it again. 6.1 also makes `kube play` refuse a YAML in which two containers ask for the same `hostPort`, instead of failing later at start. See [Appendix 95](95-podman-6-changes.md).

> **Podman 5.x:** `kube generate` drops the healthcheck; add the `livenessProbe` to the YAML by hand.

> **Note:** The generated YAML may need some cleanup before using in Kubernetes — generated specs often include Podman-specific annotations or fields that Kubernetes ignores or rejects.

[↑ Back to TOC](#table-of-contents)

---

## Production Note: Quadlet `.kube` Units

For production use on RHEL/Fedora, combine `kube play` with Quadlet using a `.kube` unit. This gives you systemd lifecycle management (auto-restart, boot start, journald logs) over a YAML-defined pod.

**Example `.kube` unit:**

```ini
# examples/quadlet/webpod.kube
[Kube]
# Relative paths are resolved from the directory of the .kube file:
Yaml=./webpod.yaml

[Service]
Restart=always

[Install]
WantedBy=default.target
```

Install and start:

```bash
# Install the unit and its YAML together as one application named "webpod".
# Podman copies both to ~/.config/containers/systemd/webpod/ and runs daemon-reload.
podman quadlet install --application webpod \
  examples/quadlet/webpod.kube examples/quadlet/webpod.yaml
podman quadlet list  # webpod.kube -> webpod.service, APPLICATION webpod
systemctl --user start webpod.service  # start the YAML-defined pod
systemctl --user status webpod.service  # show status
```

> **Podman 5.x:** on 5.6–5.8, `podman quadlet install` also works. On 5.5 and older, copy both files by hand: `mkdir -p ~/.config/containers/systemd && cp examples/quadlet/webpod.kube examples/quadlet/webpod.yaml ~/.config/containers/systemd/ && systemctl --user daemon-reload`.

> **Changed in Podman 6:** a non-Quadlet file such as `webpod.yaml` is only accepted as part of an application. `podman quadlet install examples/quadlet/webpod.kube examples/quadlet/webpod.yaml` without `--application` installs the `.kube` file and fails on the YAML with `unsupported quadlet extension (".yaml")`. See [Appendix 95](95-podman-6-changes.md).

> **Note:** `examples/quadlet/webpod.yaml` publishes on host port **10124**, not 10120 like `examples/kube/webpod.yaml` from the earlier lab — intentionally, so you can run both versions side by side without a port conflict.

Verify:

```bash
podman pod ps --filter name=webpod  # confirm pod is running
curl -sS -o /dev/null -w '%{http_code}\n' http://127.0.0.1:10124/  # expect 200
```

Stop and clean up. Stopping alone is not enough: the unit has `WantedBy=default.target`, so it starts again at your next login or boot until you remove it.

```bash
systemctl --user stop webpod.service      # stop the service (kube down runs on stop)
podman quadlet rm --recursive webpod      # remove webpod.kube and webpod.yaml + daemon-reload
podman quadlet list                       # webpod is gone
```

Manual alternative: `rm -rf ~/.config/containers/systemd/webpod ~/.config/containers/systemd/webpod.kube ~/.config/containers/systemd/webpod.yaml && systemctl --user daemon-reload`.

> **When to use this:** If you want the YAML definition workflow but need systemd reliability and reboot persistence. See Module 11 for full Quadlet details.

[↑ Back to TOC](#table-of-contents)

---

## Secrets Note — Base64 Is Not Encryption

Kubernetes `Secret` objects encode their values in base64:

```yaml
apiVersion: v1
kind: Secret
metadata:
  name: my-secret
data:
  password: Y29ycmVjdC1ob3JzZS1iYXR0ZXJ5LXN0YXBsZQ==  # base64 of "correct-horse-battery-staple"
```

**Base64 is encoding, not encryption.** Anyone who can read the YAML file can decode it in seconds:

```bash
echo 'Y29ycmVjdC1ob3JzZS1iYXR0ZXJ5LXN0YXBsZQ==' | base64 -d  # decodes to plaintext instantly
```

```mermaid
flowchart TD
    A["plaintext secret<br/>'correct-horse-battery-staple'"]
    A -->|"base64 encode"| B["Y29ycmVjdC1ob3JzZS1iYXR0ZXJ5LXN0YXBsZQ=="]
    B -->|"anyone can decode"| A
    B -->|"commit to git"| C["Secret is now public ❌"]
```

**Never commit YAML with base64-encoded secrets to a git repository unless:**
- The repository is fully private AND
- You have audited all access AND
- You accept that anyone with repo access can decode the secrets instantly.

**Better alternatives for dev/local use:**

- **Podman secrets** — store via `podman secret create`, reference by name in YAML (not the value).
- **SOPS** — encrypts the values in the YAML file using real cryptography.
- **Out-of-band provisioning** — create Podman secrets ahead of time; the YAML just references names.

[↑ Back to TOC](#table-of-contents)

---

## Limitations To Know

`podman kube play` is not a Kubernetes cluster. The following limitations are important to understand before designing around it:

**Not supported or limited:**
- `Service` resources (no ClusterIP, no load balancer, no service discovery across pods).
- `Ingress` resources (no ingress controller).
- `StatefulSet` and `CronJob` (not created).
- `Job` and `DaemonSet` are created once. There is no Job controller and no per-node DaemonSet controller.
- Replicas and rolling updates: a `Deployment` gives one pod, and nothing tracks replica state.
- Namespace isolation (Kubernetes namespaces, not Linux namespaces).
- Resource quotas and admission controllers.

**Behavioral differences from Kubernetes:**
- Liveness/readiness probes are honored for the container but have no pod rescheduling effect.
- `hostPort` semantics work but `containerPort` alone does not publish.
- Volume claims create Podman named volumes, not Kubernetes PVs.

> **Practical rule:** Use `podman kube play` for local development and testing of Pod specs. Use a real Kubernetes cluster (or at minimum `minikube`/`kind`) for testing Deployment/Service/Ingress resources.

[↑ Back to TOC](#table-of-contents)

---

## Teardown — Always Use `podman kube down`

When you create resources with `podman kube play`, use the matching teardown command:

```bash
podman kube down examples/kube/webpod.yaml  # tear down all resources created by this YAML
```

Why `kube down` instead of `podman pod rm`:

- It reads the YAML to determine the exact resources that were created.
- It removes containers, the pod, and optionally volumes in the correct order.
- It handles ConfigMaps, multiple pods (if the YAML defines several), and associated volumes.

If you want to also remove volumes created by PersistentVolumeClaims in the YAML:

```bash
podman kube down --force examples/kube/webpod.yaml  # tear down and remove associated volumes
```

> **Warning:** `--force` deletes volumes and their data. Only use it in labs or when you have verified the data is not needed.

[↑ Back to TOC](#table-of-contents)

---

## Checkpoint

Before moving on, confirm you can answer these:

- [ ] I can run a pod from a Kubernetes YAML file and confirm it is working.
- [ ] I know the right command to tear down resources created by `kube play`.
- [ ] I can explain why base64 in a YAML `Secret` is not encryption.
- [ ] I can generate YAML from an existing Podman pod with `podman kube generate`.
- [ ] I understand the key limitations: no Service, no Ingress, no rolling updates.
- [ ] I know how to use a Quadlet `.kube` unit for production YAML-defined services.

[↑ Back to TOC](#table-of-contents)

---

## Quick Quiz

1. Why is base64 not a secret storage mechanism?

2. What is the safest teardown command for resources created by `podman kube play`?

3. You have a Kubernetes `Deployment` YAML with `replicas: 3` that you want to run locally with `podman kube play`. It uses a `Service` for internal DNS. How many pods do you get, and what will not work?

4. What is the advantage of using a Quadlet `.kube` unit over running `podman kube play` directly?

[↑ Back to TOC](#table-of-contents)

---

## Further Reading

- `podman-kube-play(1)`: https://docs.podman.io/en/latest/markdown/podman-kube-play.1.html
- `podman-kube-down(1)`: https://docs.podman.io/en/latest/markdown/podman-kube-down.1.html
- `podman-kube-generate(1)`: https://docs.podman.io/en/latest/markdown/podman-kube-generate.1.html
- Quadlet `.kube` units: https://docs.podman.io/en/latest/markdown/podman-kube.unit.5.html
- Kubernetes objects overview: https://kubernetes.io/docs/concepts/overview/working-with-objects/kubernetes-objects/
- Kubernetes Secrets (base64 caveat): https://kubernetes.io/docs/concepts/configuration/secret/
- SOPS (encrypted secrets in git): https://github.com/getsops/sops

[↑ Back to TOC](#table-of-contents)

---

© 2026 UncleJS — Licensed under [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/)
