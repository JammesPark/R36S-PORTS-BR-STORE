import hashlib,json,sys,zipfile
with zipfile.ZipFile(sys.argv[1]) as z:
    m=json.loads(z.read("update_manifest.json"))
    manifest={x["path"]:x for x in m["files"]}
    path=next(p for p in manifest if p.endswith("/bin/aria2c-arm64"))
    b=z.read(path)
    assert b[:5]==b"\x7fELF\x02" and int.from_bytes(b[18:20],"little")==183
    sha=hashlib.sha256(b).hexdigest()
    assert manifest[path]["sha256"]==sha==z.read(path+".sha256").decode().split()[0]
    root=path.split("/bin/")[0]
    assert root+"/licenses/ARIA2-COPYING.txt" in manifest
    assert root+"/licenses/ARIA2-BUILD.txt" in manifest
print("PASS bundled ARM64 binary, manifest and source notices")
