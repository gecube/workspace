# This workspace

You run in a developer's workspace: one long-lived Kubernetes pod. Every
session and agent of that developer shares its processes, its memory limit,
`/tmp` and the home volume. A pod restart kills all of them, so the rules below
are about not causing one.

## Disk

- **`df` does not show your limits.** `/tmp` sits on the node's disk, and `df`
  reports the whole node. Run `ws-df` for the real numbers: memory, `/tmp` and
  home against their limits, and when `/tmp` will be full at the current rate.
- **`/tmp` is fast local disk with a hard limit per workspace. Past the limit
  Kubernetes evicts the whole pod**: every session, agent and tmux window dies.
  Put build output and caches here, and remove what you made when the task is
  done.
- **`/home/dev` is a network volume that survives restarts.** Keep sources and
  what must outlive the pod here. It does not grow by itself and never
  shrinks: no caches, build output or downloads.
- **Share caches, do not copy them per task.** Use one Go build cache and one
  module cache for every task (`go env GOCACHE GOMODCACHE`); never point
  `GOCACHE` or `GOMODCACHE` at a per-task directory. Go's cache is safe for
  parallel builds. A Rust `target/` is the biggest thing a task leaves:
  `cargo clean` it, or delete it, when the task ends.
- Before a large download or build, run `ws-df`. Above 70% of `/tmp`, remove
  your own leftovers first; if it stays high, tell the developer instead of
  carrying on.

## Docker

When `DOCKER_HOST` is set, `docker` talks to kubedock, not to a Docker daemon.
kubedock runs each container as a Kubernetes pod of its own, under gVisor, on
a separate server. Without `DOCKER_HOST` there is no Docker here.

- **Works:** `docker run`, `create`, `start`, `stop`, `rm`, `exec`, `logs`,
  `inspect`, `cp`, `ps`; published ports (`-p`) on `localhost`; Testcontainers.
- **Does not work:** `docker build` (and compose `build:`), `--privileged`,
  `--network host`, `--pid host`, devices, Docker in Docker. Build images
  elsewhere and run them from a registry.
- **Bind mounts are copied, not shared:** `-v /path:/dir` copies `/path` into
  the container when it starts. Later changes on either side are not seen.
- **Starting is slow:** the first container can take one to two minutes while
  a server is created. Give Testcontainers a startup timeout of at least three
  minutes.
- **Clean up after yourself.** A container lives until it is removed or the
  workspace restarts. Use `docker run --rm`, `docker rm -f`. Testcontainers'
  Ryuk is off (`TESTCONTAINERS_RYUK_DISABLED=true`), so a test that was killed
  leaves its containers: find them with `docker ps -a` and remove them.
- **Limits** for all containers of the workspace together: 30 containers,
  4 CPU and 8 GiB requested. A container without a memory limit gets 2 GiB.
- **Prefer a container to an embedded database.** A PostgreSQL started inside
  the workspace takes its memory and `/tmp`; `postgres` in a container does
  not.
