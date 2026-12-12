#!/usr/bin/env bash
set -euo pipefail
# Runs on every boot: ComfyUI, nodes and models live in the persistent /data volume and are skipped
# when present, but the pip packages live in the container and vanish whenever it is recreated.
bash /app/scripts/setup.sh
exec python "$COMFY_DIR/main.py" --listen 0.0.0.0 --port 8188 "$@"
