#!/usr/bin/env python3
"""AmberELEC artwork: never write metadata while its frontend owns it."""
import argparse
import os
from pathlib import Path
import shutil
import stat
import subprocess
import tempfile
import xml.etree.ElementTree as ET

IDENTITIES = {
    "r36sportsbrstore": "R36S PORTS BR STORE",
}
ART = (("image", "image", "cover.png"), ("thumbnail", "thumb", "cover.png"),
       ("marquee", "marquee", "logo.png"), ("fanart", "fanart", "fanart.png"))
CONFIG = Path("/storage/.config/emulationstation/gamelists/ports/gamelist.xml")
UNIT = "emustation.service"

def log(*args):
    print("[es-cover]", *args, flush=True)

def regular(path):
    return path.is_file() and not path.is_symlink()

def identity(ports, app):
    name = IDENTITIES.get(app.name)
    if not name or app.is_symlink() or app.resolve().parent != ports.resolve():
        raise ValueError("invalid store directory")
    if not regular(ports / (name + ".sh")) or not regular(app / "cover.png"):
        raise ValueError("launcher or cover missing")
    return name

def media(ports, app, name):
    images = ports / "images"
    if images.is_symlink():
        raise ValueError("images directory is a symlink")
    images.mkdir(exist_ok=True)
    result = {}
    for tag, suffix, file in ART:
        src = app / file
        if not regular(src):
            continue
        # Existing scraper or user images take precedence. Never overwrite.
        names = [name + "-" + suffix + ext for ext in (".png", ".jpg")]
        if tag == "image":
            names += [name + ext for ext in (".png", ".jpg")]
        existing = next((images / n for n in names if regular(images / n)), None)
        if existing is None:
            dst = images / names[0]
            try:
                with src.open("rb") as f, dst.open("xb") as out:
                    try:
                        shutil.copyfileobj(f, out)
                        out.flush()
                        os.fsync(out.fileno())
                    except BaseException:
                        dst.unlink(missing_ok=True)
                        raise
                existing = dst
            except FileExistsError:
                if not regular(dst):
                    raise ValueError("unsafe artwork destination")
                existing = dst
        result[tag] = "./" + existing.relative_to(ports).as_posix()
    return result

def metadata_path(ports, config=CONFIG):
    # AmberELEC SystemData::getGamelistPath: ROM root first, config fallback.
    primary = ports / "gamelist.xml"
    for p in (primary, config):
        if p.is_symlink():
            raise ValueError("gamelist symlink refused")
        if p.exists():
            if not regular(p):
                raise ValueError("invalid gamelist")
            return p
    return primary

def plan(ports, app, config=CONFIG):
    name = identity(ports, app)
    path = metadata_path(ports, config)
    original = path.read_bytes() if path.exists() else None
    if original is not None:
        # Fail closed on invalid XML, rather than discard other games.
        root = ET.fromstring(original, parser=ET.XMLParser(target=ET.TreeBuilder(insert_comments=True, insert_pis=True)))
        if root.tag != "gameList":
            raise ValueError("invalid gamelist root")
    else:
        root = ET.Element("gameList")
    art = media(ports, app, name)
    target = (ports / (name + ".sh")).resolve()
    matches = []
    for game in root.findall("game"):
        value = (game.findtext("path") or "").strip()
        entry = ports / value
        if value and entry.name == target.name and not entry.is_symlink() and entry.resolve() == target:
            matches.append(game)
    changed = not matches
    if not matches:
        game = ET.SubElement(root, "game")
        ET.SubElement(game, "path").text = "./" + name + ".sh"
        ET.SubElement(game, "name").text = name
        matches = [game]
    for game in matches:
        for tag, value in art.items():
            fields = game.findall(tag)
            if not fields:
                ET.SubElement(game, tag).text = value
                changed = True
            else:
                for field in fields:
                    old = (field.text or "").strip()
                    # Preserve all custom references, including other channels.
                    if not old:
                        field.text = value
                        changed = True
    return path, original, root, changed

def apply(ports, app, config=CONFIG):
    path, original, root, changed = plan(ports, app, config)
    if not changed:
        return False
    if original is not None:
        backup = path.with_name(path.name + ".r36sportsbr-official-cover.bak")
        if backup.is_symlink():
            raise ValueError("unsafe backup")
        try:
            with backup.open("xb") as f:
                f.write(original)
                f.flush()
                os.fsync(f.fileno())
        except FileExistsError:
            if not regular(backup):
                raise ValueError("invalid backup")
    fd, temp = tempfile.mkstemp(prefix=".r36sportsbr-official-cover-", dir=path.parent)
    try:
        with os.fdopen(fd, "wb") as f:
            ET.ElementTree(root).write(f, encoding="utf-8", xml_declaration=True)
            f.flush()
            os.fsync(f.fileno())
        if original is not None:
            os.chmod(temp, stat.S_IMODE(path.stat().st_mode))
        else:
            os.chmod(temp, 0o644)
        if path.is_symlink() or (path.read_bytes() if path.exists() else None) != original:
            raise ValueError("gamelist changed concurrently")
        os.replace(temp, path)
    finally:
        if os.path.exists(temp):
            os.unlink(temp)
    log("metadata repaired:", path)
    return True

def ctl(*args):
    return subprocess.run(["systemctl", *args], timeout=45, check=False).returncode

def repair(ports, app, config=CONFIG, control=ctl):
    # Only a detached unit calls this, on clean app exit.
    if not plan(ports, app, config)[3]:
        return
    if control("is-active", "--quiet", UNIT) != 0:
        raise RuntimeError("frontend is not active; refusing to stop unknown state")
    try:
        if control("stop", UNIT) != 0 or control("is-active", "--quiet", UNIT) != 3:
            raise RuntimeError("frontend did not stop cleanly; metadata unchanged")
        apply(ports, app, config)
    finally:
        if control("start", UNIT) != 0:
            raise RuntimeError("frontend restart failed")

def main():
    p = argparse.ArgumentParser()
    p.add_argument("mode", choices=["prepare", "repair"])
    p.add_argument("ports", type=Path)
    p.add_argument("app", type=Path)
    a = p.parse_args()
    try:
        if a.mode == "prepare":
            path, _, _, changed = plan(a.ports, a.app)
            log("selected gamelist:", path, "repair needed:", changed)
            return 10 if changed else 0
        repair(a.ports, a.app)
        return 0
    except Exception as e:
        log("error:", e)
        return 1

if __name__ == "__main__":
    raise SystemExit(main())
