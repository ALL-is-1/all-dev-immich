#!/usr/bin/env bash
# build-immich-ml-stage.sh — override-stage for the `ml` part (R4). Build-time only.
# immich_ml re-execs itself as `python -m gunicorn`, so `python` must be the venv's python3.
set -euo pipefail
craftctl default
ln -sfn python3 "$CRAFT_STAGE/bin/python"
