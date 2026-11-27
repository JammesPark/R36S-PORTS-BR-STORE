#!/usr/bin/env python3
"""Warm all PORTS cover objects through the read-only Cloudflare Worker.
This script is intentionally safe for CI: no Cloudflare credentials and no OTA.
"""
import concurrent.futures
import json
import os
import sys
import time
import urllib.error
import urllib.request
from collections import Counter
from pathlib import Path

MANIFEST = Path(__file__).resolve().parents[1] / "catalogo_capas.json"
HOST = "https://r36s-ports-br-covers.james-spanico.workers.dev"
MAX_RETRIES = 3
MAX_BYTES = 2 * 1024 * 1024
MAX_WORKERS = 3


def valid(data, ext):
    if len(data) < 16 or len(data) > MAX_BYTES:
        return False
    if ext == "png":
        return data.startswith(b"\x89PNG\r\n\x1a\n")
    if ext == "jpg":
        return data.startswith(b"\xff\xd8\xff")
    if ext == "webp":
        return data[:4] == b"RIFF" and data[8:12] == b"WEBP"
    return False


def warm(cover):
    key = cover["key"]
    ext = cover["ext"]
    url = HOST + "/" + key
    error = ""
    for attempt in range(1, MAX_RETRIES + 1):
        try:
            request = urllib.request.Request(
                url, headers={"User-Agent": "R36SPORTSBR-STORE-Experimental-Cover-Audit/1.0"}
            )
            with urllib.request.urlopen(request, timeout=70) as resp:
                data = resp.read(MAX_BYTES + 1)
                cache = resp.headers.get("X-Cover-Cache", "unknown")
                if not valid(data, ext):
                    raise ValueError("image signature/size mismatch")
            return key, True, len(data), cache
        except (urllib.error.URLError, OSError, ValueError) as exc:
            error = str(exc)[:160]
            if attempt < MAX_RETRIES:
                time.sleep(attempt * 3)
    return key, False, 0, error


def main():
    document = json.loads(MANIFEST.read_text(encoding="utf-8"))
    covers = document["covers"]
    assert document["total"] == len(covers) == 104
    assert len({x["key"] for x in covers}) == len(covers)
    print(f"Warming {len(covers)} registered PORTS covers -> {HOST}", flush=True)
    results = []
    with concurrent.futures.ThreadPoolExecutor(max_workers=MAX_WORKERS) as pool:
        futures = {pool.submit(warm, cover): cover for cover in covers}
        for fut in concurrent.futures.as_completed(futures):
            item = futures[fut]
            try:
                key, good, size, detail = fut.result()
            except Exception as exc:
                key, good, size, detail = item["key"], False, 0, str(exc)[:160]
            results.append((key, good, size, detail))
            print(f"{'OK' if good else 'FAIL'} {key} {size} bytes | {detail}", flush=True)
    successes = sum(1 for r in results if r[1])
    print(f"RESULT: {successes}/{len(covers)} covers validated; missing: {len(covers)-successes}", flush=True)
    failed = [x[0] for x in results if not x[1]]
    if failed:
        print("Failed objects (retain Archive cover URLs in catalog until resolved):")
        for key in failed:
            print(" - " + key)
        return 1
    print("All covers are reachable and have valid image signatures.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
