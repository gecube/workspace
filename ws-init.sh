#!/bin/sh
# PID 1 of the workspace (under tini). On first start it seeds the empty
# /home/dev (the PVC) with defaults, then just keeps the container alive:
# ContainerSSH execs sessions into it.
set -eu

H=/home/dev
if [ ! -e "$H/.ws-initialized" ]; then
  cp -r --update=none /etc/skel/. "$H"/
  touch "$H/.ws-initialized"
fi

# Codex reads its global instructions from ~/.codex/AGENTS.md: point it at the
# workspace notes, unless the developer keeps a file of their own there.
mkdir -p "$H/.codex" 2>/dev/null || true
if [ ! -e "$H/.codex/AGENTS.md" ] && [ ! -L "$H/.codex/AGENTS.md" ]; then
  ln -s /etc/workspace/AGENTS.md "$H/.codex/AGENTS.md" 2>/dev/null || true
fi

exec sleep infinity
