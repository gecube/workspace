#!/bin/sh
# The workspace's real disk and memory use against its limits. `df` cannot
# show them: /tmp sits on the node's disk, and its limit is the pod's.
# WS_SELF_URL is set by the pod spec: the node exporter's /self endpoint.
set -eu
if [ -z "${WS_SELF_URL:-}" ]; then
  echo "ws-df: WS_SELF_URL is not set in this workspace" >&2
  exit 1
fi
exec curl -fsS --max-time 5 "${WS_SELF_URL}?format=text"
