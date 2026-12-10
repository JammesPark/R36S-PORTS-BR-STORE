#!/usr/bin/env python3
"""Verify the ARM64 codec bundle is present, hashed in the manifest, and not a symlink."""
import hashlib, json, stat, struct, sys, zipfile
from pathlib import Path
codecs = ("libtheoradec.so.1", "libogg.so.0")
names = (*codecs, "LICENSE-libtheora.txt", "LICENSE-libogg.txt", "DEBIAN-PACKAGES.txt", "SHA256SUMS.txt")
with zipfile.ZipFile(sys.argv[1]) as z:
    assert z.testzip() is None
    manifest = json.loads(z.read("update_manifest.json"))
    listed = {f["path"]: f for f in manifest["files"]}
    roots = {n.split("/")[0] for n in listed if "/runtime-compat/aarch64/" in n}
    assert len(roots) == 1, roots
    base = roots.pop() + "/runtime-compat/aarch64/"
    for name in names:
        p = base + name
        assert p in listed and p in z.namelist(), p
        assert not stat.S_ISLNK(z.getinfo(p).external_attr >> 16), p
        b = z.read(p)
        assert hashlib.sha256(b).hexdigest() == listed[p]["sha256"] and len(b) == listed[p]["size"], p
    expected = dict((n, h) for h, n in (line.split() for line in z.read(base+"SHA256SUMS.txt").decode().splitlines()))
    assert set(expected) == set(codecs)
    for name in codecs:
        b = z.read(base+name)
        assert b[:6] == b"\x7fELF\x02\x01" and struct.unpack_from("<HH", b, 16) == (3, 183), name
        assert hashlib.sha256(b).hexdigest() == expected[name], name
print("PASS ARM64 codec bundle: ELF, SHA256, isolated path, licenses and manifest")
