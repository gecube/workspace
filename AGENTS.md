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

- **Works:** `docker run` (also `-d`, `--rm`), `create`, `start`, `stop`,
  `rm`, `exec`, `logs`, `inspect`, `cp`, `ps`, `pull`; published ports (`-p`)
  on `localhost`; networks with aliases; Testcontainers.
- **Does not work:** `docker build` (the API answers 501), so neither does
  compose `build:`. Build images elsewhere and run them from a registry.
- **Ignored without an error:** `--privileged` and `--network host`; expect
  the same of other host-level options (`--cap-add`, `--pid host`, devices).
  The container starts, unprivileged and in its own network, so a test that
  needs them fails later in a confusing way.
- **Bind mounts are copies:** `-v /src:/dst` copies `/src` into the container
  when it starts. Nothing written inside comes back, and later changes on the
  host are not seen. Only paths under `/tmp` and `/home/dev` can be mounted.
  Use `docker cp` to get files out.
- **Copies are held in memory, so keep them under about 100 MB.** kubedock
  reads a whole `docker cp` archive or bind mount into memory, about nine
  times its size. Past its limit it is killed, and a restarted kubedock
  deletes every container of the workspace. For bigger data, fetch it inside
  the container (`curl`, `git clone`) or copy it in parts. Speed is fine:
  tens of MB/s, about a thousand small files a second.
- **Network aliases need a known port.** `--network-alias db` resolves only if
  kubedock knows the container's ports: `docker pull` the image first, or pass
  `--expose <port>` or `-p`. Testcontainers and compose pull first.
- **Starting can be slow:** a few seconds when a server is up, up to about
  three minutes when one has to be created. Give Testcontainers a startup
  timeout of at least four minutes.
- **Clean up after yourself.** A container lives until it is removed or the
  workspace restarts. Use `docker run --rm`, `docker rm -f`. Testcontainers'
  Ryuk is off (`TESTCONTAINERS_RYUK_DISABLED=true`), so a test that was killed
  leaves its containers: find them with `docker ps -a` and remove them.
- **Limits** for all containers of the workspace together: 30 containers,
  4 CPU and 8 GiB requested. A container without a memory limit gets 2 GiB.
- **Prefer a container to an embedded database.** A PostgreSQL started inside
  the workspace takes its memory and `/tmp`; `postgres` in a container does
  not.
