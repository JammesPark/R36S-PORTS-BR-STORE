#!/usr/bin/env python3
"""Audit public Archive.org account filter: subject: 'Port R36s'.
Compare exact Archive identifiers with the 138-game official ports catalogue.
Read-only; never downloads .7z files, modifies accounts or prints uploader email.
"""
import json
import urllib.parse
import urllib.request
from pathlib import Path

ROOT=Path(__file__).resolve().parents[1]
CATALOG=ROOT/"game/catalog/catalog.json"
UA="R36SPORTSBR-STORE-FilterAudit/1.0"

def fetch(url):
    req=urllib.request.Request(url,headers={"User-Agent":UA,"Accept":"application/json"})
    with urllib.request.urlopen(req,timeout=35) as r:
        return json.loads(r.read(8000000))

def search(q):
    params=urllib.parse.urlencode([("q",q),("fl[]","identifier"),("fl[]","title"),("fl[]","mediatype"),("fl[]","subject"),("rows","250"),("page","1"),("output","json")])
    obj=fetch("https://archive.org/advancedsearch.php?"+params)["response"]
    return obj["numFound"],obj["docs"]

def main():
    catalog=json.loads(CATALOG.read_text(encoding="utf-8"))
    known={}
    name_to_ids={}
    for p in catalog["ports"]:
        parts=urllib.parse.urlparse(p["download_url"]).path.split("/")
        if len(parts)<4: raise ValueError("bad catalog url for "+p["id"])
        identifier=urllib.parse.unquote(parts[2])
        known[identifier]=p
        name_to_ids.setdefault(p["name"].casefold(),[]).append(p["id"])
    assert len(known)==len(catalog["ports"])==138
    sample=fetch("https://archive.org/metadata/action-squad-1795482224")
    uploader=sample["metadata"].get("uploader")
    if not uploader: raise ValueError("No uploader in sample metadata")
    sanitized=str(uploader).replace('"',"")
    q='uploader:"'+sanitized+'" AND subject:"Port R36s"'
    variants=[
      ("subject_exact",q),
      ("subject_fuzzy", 'uploader:"'+sanitized+'" AND subject:Port AND subject:R36s'),
      ("subject_only", 'subject:"Port R36s"'),
    ]
    for label,query in variants:
        count,docs=search(query)
        matches=sum(1 for d in docs if d.get("identifier") in known)
        print("QUERY",label,"RESULTS",count,"MATCHED",matches,flush=True)
        if label=="subject_exact":
            chosen=docs
            if count>250: raise ValueError("more than 250 search results: paginate")
    known_ids=set(known)
    filtered_ids={d["identifier"] for d in chosen if "identifier" in d}
    missing=[d for d in chosen if d.get("identifier") not in known]
    extra_older=sorted(known_ids-filtered_ids)
    print("FILTERED_RESULTS",len(chosen),"CATALOGUE",len(known),"FILTERED_IN_CATALOG",len(filtered_ids & known_ids),
          "FILTERED_MISSING",len(missing),"CATALOG_OUTSIDE_FILTER",len(extra_older),flush=True)
    for d in sorted(missing,key=lambda x:x.get("title","").casefold()):
        ident=d["identifier"]; title=d.get("title") or ""
        meta=fetch("https://archive.org/metadata/"+urllib.parse.quote(ident,safe=""))
        raw=[x for x in meta.get("files",[]) if x.get("source")!="derivative"]
        archives=[x for x in raw if x.get("name","").lower().endswith((".7z",".zip",".rar"))]
        pics=[x for x in raw if x.get("name","").lower().endswith((".png",".jpg",".jpeg",".webp"))]
        dup=[p["name"] for p in known.values() if p["name"].casefold()==title.casefold()]
        print("FILTER_MISSING",json.dumps({"identifier":ident,"title":title,
            "archive_count":len(archives),"archive_files":[x.get("name") for x in archives][:3],
            "cover_count":len(pics),"cover_files":[x.get("name") for x in pics][:3],
            "possible_name_duplicate":dup},ensure_ascii=False),flush=True)
    for ident in extra_older:
        print("CATALOG_OUTSIDE_FILTER",json.dumps({"identifier":ident,"name":known[ident]["name"]},ensure_ascii=False),flush=True)
    print("RESULT: read-only filtered Archive audit complete",flush=True)

if __name__=="__main__":
    main()
