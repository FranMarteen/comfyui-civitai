#!/usr/bin/env python3
"""Run an API-format workflow on a running ComfyUI and save what it produces.

Usage:
  run_workflow.py workflows/01_txt2img_sdxl.json [--host http://127.0.0.1:8188] [--out outputs]

Good as a smoke test right after a deploy: no browser needed, and errors name the node that failed.
"""
import argparse
import json
import sys
import time
from pathlib import Path

import requests


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("workflow")
    p.add_argument("--host", default="http://127.0.0.1:8188")
    p.add_argument("--out", default="outputs")
    a = p.parse_args()

    workflow = json.loads(Path(a.workflow).read_text(encoding="utf-8"))
    r = requests.post(f"{a.host}/prompt", json={"prompt": workflow}, timeout=60)
    if r.status_code != 200:
        # ComfyUI rejects a workflow before running it when a model file is missing or an input is wrong.
        body = r.json()
        print("rejected:", body.get("error", {}).get("message", r.text))
        for node_id, err in (body.get("node_errors") or {}).items():
            for e in err["errors"]:
                print(f"  node {node_id} ({err['class_type']}): {e['message']} {e['details']}")
        sys.exit(1)
    prompt_id = r.json()["prompt_id"]
    print(f"queued {prompt_id}")

    start = time.time()
    while True:
        hist = requests.get(f"{a.host}/history/{prompt_id}", timeout=60).json()
        if prompt_id in hist:
            break
        time.sleep(1)
    run = hist[prompt_id]
    if run["status"]["status_str"] != "success":
        for kind, msg in run["status"]["messages"]:
            if kind == "execution_error":
                print(f"failed at node {msg['node_id']} ({msg['node_type']}): {msg['exception_message'].strip()}")
        sys.exit(1)

    out_dir = Path(a.out)
    out_dir.mkdir(parents=True, exist_ok=True)
    for node in run["outputs"].values():
        for files in node.values():  # "images" holds stills and videos alike
            for f in files:
                if not isinstance(f, dict) or "filename" not in f:
                    continue
                data = requests.get(f"{a.host}/view", params=f, timeout=300).content
                (out_dir / f["filename"]).write_bytes(data)
                print(f"saved  {out_dir / f['filename']}")
    print(f"done in {time.time() - start:.0f}s")


if __name__ == "__main__":
    main()
