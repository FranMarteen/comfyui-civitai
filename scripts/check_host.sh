#!/usr/bin/env bash
# Preflight for a GPU host (Hostinger, RunPod, ...). Run it before `docker compose up`:
#   bash scripts/check_host.sh
# It only reads; the last check pulls the base image (~4 GB), which the build reuses.
set -u
REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
IMAGE="$(awk '/^FROM/ {print $2; exit}' "$REPO_DIR/docker/Dockerfile")"
NEED_GB=60   # ~37.5 GB of models in models.yaml + image + ComfyUI + outputs
fail=0
ok()  { echo "  OK    $*"; }
bad() { echo "  FAIL  $*"; fail=1; }

echo "GPU"
if gpu="$(nvidia-smi --query-gpu=name,memory.total,driver_version --format=csv,noheader 2>/dev/null)"; then
  ok "$gpu"
  vram="$(nvidia-smi --query-gpu=memory.total --format=csv,noheader,nounits | head -1)"
  [ "$vram" -ge 23000 ] && ok "VRAM fits every workflow, including Wan video (06)"     || echo "  WARN  ${vram} MiB VRAM: SDXL workflows 01-05 are fine; Wan video (06) wants 24 GB"
else
  bad "nvidia-smi does not work: no NVIDIA GPU or no driver"
fi

echo "Disk"
free_gb="$(df -BG --output=avail "$REPO_DIR" | tail -1 | tr -dc 0-9)"
[ "$free_gb" -ge "$NEED_GB" ] && ok "${free_gb} GB free" || bad "${free_gb} GB free, need about ${NEED_GB} GB"

echo "Docker"
docker --version >/dev/null 2>&1 && ok "$(docker --version)" || bad "docker is not installed"
docker compose version >/dev/null 2>&1 && ok "$(docker compose version)" || bad "docker compose plugin is missing"

echo "GPU inside Docker ($IMAGE)"
if out="$(docker run --rm --gpus all "$IMAGE" python -c 'import torch; print(torch.__version__, torch.cuda.is_available(), torch.cuda.get_device_name(0))' 2>&1)"; then
  case "$out" in *" True "*) ok "$out" ;; *) bad "PyTorch does not see the GPU: $out" ;; esac
else
  bad "container cannot use the GPU (install nvidia-container-toolkit, or the driver is too old): $(echo "$out" | tail -1)"
fi

echo
[ "$fail" -eq 0 ] && echo "Host is ready: cp .env.example .env, fill it, then docker compose up -d --build"   || echo "Fix the FAIL lines before starting."
exit "$fail"
