#!/bin/bash
# build-rclone.sh — build rclone for the all-360storage connector (called from the
# `all360-rclone` part's override-build, R4; build-time only, never shipped).
# Runs in the part's build dir (rclone source at the pinned tag).
set -euo pipefail
RCLONE_VERSION=v1.73.5     # keep equal to the part's source-tag
go build -ldflags "-s -w -X github.com/rclone/rclone/fs.Version=${RCLONE_VERSION}" \
  -o "${CRAFT_PART_INSTALL}/bin/rclone" .
