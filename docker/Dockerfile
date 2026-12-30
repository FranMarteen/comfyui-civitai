# ComfyUI flags PyTorch older than 2.8 as unsupported. CUDA 12.6 runs on host drivers 560+;
# scripts/check_host.sh confirms this image sees the GPU before you build.
FROM pytorch/pytorch:2.14.1-cuda12.6-cudnn9-runtime

RUN apt-get update && apt-get install -y --no-install-recommends git curl libgl1 libglib2.0-0 \
    && rm -rf /var/lib/apt/lists/*

# Debian-based image marks its Python as externally managed (PEP 668); this is a throwaway container.
ENV PIP_BREAK_SYSTEM_PACKAGES=1

WORKDIR /app
COPY requirements.txt custom_nodes.txt models.yaml ./
COPY scripts ./scripts
COPY workflows ./workflows

ENV COMFY_DIR=/data/ComfyUI
EXPOSE 8188
COPY docker/entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh
ENTRYPOINT ["/entrypoint.sh"]
