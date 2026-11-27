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
import urllib.parse
from collections import Counter
from pathlib import Path

MANIFEST = Path(__file__).resolve().parents[1] / "catalogo_capas.json"
HOST = "https://r36s-ports-br-covers.james-spanico.workers.dev"
MAX_RETRIES = 3
MAX_BYTES = 2 * 1024 * 1024
MAX_WORKERS = 3


def valid(data, ext):
    if len(data) < 16 or len(data) > MAX_BYTES or ext not in ("png", "jpg", "webp"):
        return False
    # Algumas capas .png do Archive sao JPEG reais: reconhecer a assinatura.
    return (data.startswith(bytes((137,80,78,71,13,10,26,10)))
            or data.startswith(bytes((255,216,255)))
            or (data[:4] == b"RIFF" and data[8:12] == b"WEBP"))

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


def investigate(cover):
    """Check origin metadata when the Worker cannot cache a cover."""
    source=cover["source"]
    print("DIAG " + cover["key"] + " from " + source, flush=True)
    try:
        req=urllib.request.Request(
            source, headers={"User-Agent":"R36SPORTSBR-STORE-Audit/1.0", "Range":"bytes=0-64"})
        with urllib.request.urlopen(req, timeout=18) as resp:
            head=resp.read(64)
            print("DIAG origin status={} type={} magic={} final={}".format(
                resp.status,resp.headers.get("Content-Type"),head[:12].hex(),resp.url),flush=True)
    except Exception as exc:
        print("DIAG origin failed: " + str(exc)[:160],flush=True)
    try:
        identifier=urllib.parse.urlparse(source).path.split("/")[2]
        req=urllib.request.Request(
            "https://archive.org/metadata/" + urllib.parse.quote(identifier),
            headers={"User-Agent":"R36SPORTSBR-STORE-Audit/1.0"})
        with urllib.request.urlopen(req,timeout=20) as resp:
            obj=json.loads(resp.read(3*1024*1024))
        images=[(f.get("name"),f.get("size")) for f in obj.get("files",[])
                if f.get("name","").lower().endswith((".png",".jpg",".jpeg",".webp"))]
        print("DIAG archive metadata " + identifier + ": " + str(images[:12]),flush=True)
    except Exception as exc:
        print("DIAG metadata failed: " + str(exc)[:160],flush=True)


def main():
    document = json.loads(MANIFEST.read_text(encoding="utf-8"))
    covers = document["covers"]
    assert document["total"] == len(covers) and len(covers) >= 104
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
        by_key={x["key"]: x for x in covers}
        with concurrent.futures.ThreadPoolExecutor(max_workers=3) as pool:
            list(pool.map(investigate,(by_key[k] for k in failed)))
        # As quatro origens com HTTP 403 ja estao documentadas e nao devem
        # bloquear a publicacao do codigo experimental com 100 capas validas.
        known_unavailable = {
            "covers/aestheta_991213be.png",
            "covers/descent-1795118297_0b4d64ab.png",
            "covers/descent-1795118971_2f86b8aa.png",
            "covers/farming-simulator-14_66ed3e23.webp",
        }
        if successes == len(covers) - len(known_unavailable) and set(failed) == known_unavailable:
            print(f"PARTIAL SUCCESS: {successes}/{len(covers)} covers stored; 4 original Archive URLs need repair.")
            return 0
        return 1
    print("All covers are reachable and have valid image signatures.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
