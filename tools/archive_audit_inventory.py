#!/usr/bin/env python3
"""Read-only audit: compare Archive.org uploader inventory to catalog identifiers.

Prints only public item identifiers, titles, file types and counts.
Never prints/records uploader email and never downloads the game archives.
No Archive credentials needed, no writes to Archive or OTA.
"""
import concurrent.futures
import json
import os
import sys
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

CATALOG = Path(__file__).resolve().parents[1] / "game/catalog/catalog.json"
AGENT = "R36SPORTSBR-STORE-ArchiveAudit/1.0"
TIMEOUT = 35


def get_json(url):
    req = urllib.request.Request(url, headers={"User-Agent": AGENT, "Accept": "application/json"})
    with urllib.request.urlopen(req, timeout=TIMEOUT) as r:
        return json.loads(r.read(8_000_000))


def advanced_search(q):
    params = urllib.parse.urlencode(
        [("q", q), ("fl[]", "identifier"), ("fl[]", "title"), ("fl[]", "mediatype"),
         ("fl[]", "publicdate"), ("rows", "250"), ("page", "1"), ("output", "json")]
    )
    result = get_json("https://archive.org/advancedsearch.php?" + params)
    return result.get("response", {}).get("numFound", 0), result.get("response", {}).get("docs", [])


def main():
    catalog = json.loads(CATALOG.read_text(encoding="utf-8"))
    known = {}
    for p in catalog["ports"]:
        u = urllib.parse.urlparse(p["download_url"]).path.split("/")
        if len(u) > 2:
            known[u[2]] = p["name"]
    print("CATALOG_ITEMS =", len(catalog["ports"]), "UNIQUE_ARCHIVE_IDS =", len(known), flush=True)

    example = "action-squad-1795482224"
    meta = get_json("https://archive.org/metadata/" + example)
    metadata = meta.get("metadata", {})
    uploader = metadata.get("uploader", "")
    # Confidential: intentionally do not print account identifier/email.
    print("ARCHIVE_METADATA_OK =", bool(metadata),
          "HAS_UPLOADER_FIELD =", bool(uploader),
          "CREATOR_IS_R36SPORTSBR =", "R36SPORTSBR" in str(metadata.get("creator", "")).upper(),
          flush=True)
    queries = []
    if uploader:
        queries.append(("uploader_exact", 'uploader:"' + str(uploader).replace('"', '') + '"'))
        queries.append(("uploader_unquoted", "uploader:" + str(uploader).replace(" ", "")))
    queries.extend([
        ("creator", 'creator:"R36SPORTSBR"'),
        ("creator_prefix", 'creator:R36SPORTSBR'),
    ])
    results = []
    for name, query in queries:
        try:
            n, docs = advanced_search(query)
            overlap = sum(1 for x in docs if x.get("identifier") in known)
            print("SEARCH", name, "total=", n, "on_catalog=", overlap, flush=True)
            results.append((n, overlap, name, docs))
        except Exception as exc:
            print("SEARCH_FAILED", name, str(exc)[:160], flush=True)
    if not results or max(x[1] for x in results) == 0:
        print("RESULT: uploader inventory unavailable through public search; cannot identify extra 14.", flush=True)
        return 0
    n, overlap, name, docs = max(results, key=lambda x:(x[1], -abs(x[0]-138)))
    print("MATCHED_QUERY =", name, "PROFILE_ITEMS =", n, "MATCHED_CATALOG =", overlap, flush=True)
    extra = [x for x in docs if x.get("identifier") and x["identifier"] not in known]
    print("EXTRA_IDENTIFIERS =", len(extra), flush=True)
    in_profile={x["identifier"] for x in docs if x.get("identifier")}
    for key in sorted(set(known)-in_profile):
        print("CATALOG_NOT_IN_UPLOADER_RESULTS",key,known[key],flush=True)
    for x in extra:
        print("EXTRA", json.dumps({"identifier":x.get("identifier"),
            "title":x.get("title"),"mediatype":x.get("mediatype")},ensure_ascii=False),flush=True)
    if not extra:
        return 0

    def inspect(item):
        identifier=item.get("identifier")
        try:
            data=get_json("https://archive.org/metadata/" + urllib.parse.quote(identifier,safe=""))
            files=[x for x in data.get("files",[]) if isinstance(x,dict) and isinstance(x.get("name"),str)]
            ports=[x for x in files if x["name"].lower().endswith((".7z",".zip",".rar")) and not x.get("source")=="derivative"]
            covers=[x for x in files if x["name"].lower().endswith((".png",".jpg",".jpeg",".webp")) and not x.get("source")=="derivative"]
            return {"identifier":identifier,"title":item.get("title"),
                "packages":[{"name":p["name"],"size":p.get("size"),
                    "md5":p.get("md5"),"sha256":p.get("sha256","")[:64]} for p in ports][:8],
                "covers":[x["name"] for x in covers][:8]}
        except Exception as exc:
            return {"identifier":identifier,"error":str(exc)[:140]}
    with concurrent.futures.ThreadPoolExecutor(max_workers=4) as pool:
        for p in pool.map(inspect,extra):
            print("AUDIT_EXTRA",json.dumps(p,ensure_ascii=False),flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
