#!/usr/bin/env python3
"""Save archives: validate before writing; never extract arbitrary tar members."""
import os
import re
import shutil
import stat
import subprocess
import sys
import tarfile
import tempfile
from pathlib import Path

SAVE_DIRS = {"conf", "savedata", "saves", "save", "userdata", "savestates"}
SAVE_EXTS = {"sav", "srm", "save", "state"}
MAX_FILES = 50000

def parts(name):
    if not name or "\\" in name or any(ord(c) < 32 or ord(c) == 127 for c in name):
        raise ValueError("unsafe path")
    p = name.split("/")
    if any(x in {"", ".", ".."} for x in p) or len(p) < 2:
        raise ValueError("unsafe relative path")
    return p

def save_path(p):
    return any(x.lower() in SAVE_DIRS for x in p[1:]) or p[-1].lower().rsplit(".", 1)[-1] in SAVE_EXTS and "." in p[-1] or bool(re.search(r"\.state[0-9]+$", p[-1].lower()))

def check(base, p, missing=False):
    dev = base.stat().st_dev
    cur = base
    for i, name in enumerate(p):
        cur = cur / name
        try:
            st = cur.lstat()
        except FileNotFoundError:
            if not missing or i == 0:
                raise
            continue
        if st.st_dev != dev or stat.S_ISLNK(st.st_mode) or os.path.ismount(cur):
            raise ValueError("link or mount in save path")
        if i < len(p)-1 and not stat.S_ISDIR(st.st_mode):
            raise ValueError("parent is not a directory")
        if not (stat.S_ISDIR(st.st_mode) or stat.S_ISREG(st.st_mode)):
            raise ValueError("special file")
    return cur

def backup(base, out, items):
    base, out = Path(base), Path(out)
    out.parent.mkdir(parents=True, exist_ok=True)
    if out.exists() or out.is_symlink():
        raise ValueError("backup already exists")
    fd, name = tempfile.mkstemp(prefix=".saves-", suffix=".tmp", dir=out.parent)
    os.close(fd)
    try:
        seen = set()
        def filter_member(m):
            p = parts(m.name)
            check(base, p)
            if not save_path(p) or not (m.isdir() or m.isfile()):
                raise ValueError("unsupported save member")
            if m.name in seen or len(seen) >= MAX_FILES:
                raise ValueError("duplicate or too many members")
            seen.add(m.name)
            return m
        with tarfile.open(name, "w:gz", dereference=False) as tar:
            for item in items:
                p = parts(item)
                if not save_path(p):
                    raise ValueError("not a save path")
                tar.add(check(base, p), arcname=item, filter=filter_member)
        if not seen:
            raise ValueError("empty backup")
        with tarfile.open(name, "r:gz") as tar:
            for member in tar:
                if member.isfile():
                    with tar.extractfile(member) as src:
                        while src.read(1024 * 1024):
                            pass
        with open(name, "rb") as handle:
            os.fsync(handle.fileno())
        if out.exists() or out.is_symlink():
            raise ValueError("backup already exists")
        os.replace(name, out)
    finally:
        if os.path.exists(name):
            os.unlink(name)

def restore(base, archive, roots):
    base, archive = Path(base), Path(archive)
    if archive.is_symlink() or not archive.is_file():
        raise ValueError("invalid backup")
    allowed = set(roots)
    if not allowed:
        raise ValueError("no registered port directory")
    for root in allowed:
        if "/" in root or root in {"", ".", ".."} or not check(base, [root]).is_dir():
            raise ValueError("invalid port directory")
    # Read and validate the whole archive, then stage its contents on the same SD.
    # Never let tar create symlinks, permissions, devices or paths directly.
    with tarfile.open(archive, "r:gz") as tar:
        members = []
        seen = set()
        total = 0
        for m in tar:
            p = parts(m.name)
            if p[0] not in allowed or not save_path(p) or not (m.isdir() or m.isfile()):
                raise ValueError("backup contains non-save or foreign path")
            if m.name in seen or len(seen) >= MAX_FILES:
                raise ValueError("duplicate or too many members")
            seen.add(m.name)
            dest = check(base, p, missing=True)
            if dest.exists() and dest.is_dir() != m.isdir():
                raise ValueError("destination type conflict")
            total += m.size if m.isfile() else 0
            members.append((m, p))
        if not members:
            raise ValueError("empty backup")
        if total > shutil.disk_usage(base).free:
            raise OSError("insufficient space for staging")
        with tempfile.TemporaryDirectory(prefix=".r36sbr-saves-", dir=base) as tmp:
            stage = Path(tmp)
            for m, p in members:
                if m.isdir():
                    continue
                dst = stage.joinpath(*p)
                dst.parent.mkdir(parents=True, exist_ok=True)
                with tar.extractfile(m) as src, dst.open("xb") as f:
                    shutil.copyfileobj(src, f, 1024 * 1024)
                    f.flush()
                    os.fsync(f.fileno())
                if dst.stat().st_size != m.size:
                    raise ValueError("incomplete save")
            # Check all destinations again before replacing any file.
            for m, p in members:
                check(base, p, missing=True)
            for m, p in members:
                dest = check(base, p, missing=True)
                if m.isdir():
                    dest.mkdir(parents=True, exist_ok=True)
                else:
                    dest.parent.mkdir(parents=True, exist_ok=True)
                    check(base, p, missing=True)
                    os.replace(stage.joinpath(*p), dest)

def main():
    op, base, device, archive, *entries = sys.argv[1:]
    base = Path(base)
    if base.resolve() != base or not base.is_dir():
        raise ValueError("invalid storage path")
    actual = subprocess.check_output(["df", "-Pk", str(base)], text=True).splitlines()[-1].split()[0]
    if actual != device:
        raise ValueError("storage changed")
    if op == "backup":
        backup(base, archive, entries)
    elif op == "restore":
        restore(base, archive, entries)
    else:
        raise ValueError("invalid operation")
    os.sync()

if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print("Save archive: " + str(exc))
        sys.exit(1)
