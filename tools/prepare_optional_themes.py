#!/usr/bin/env python3
"""Seed retained optional themes for isolated QA; ship real LÖVE screenshots."""
import hashlib,json,sys,shutil
from pathlib import Path
from PIL import Image,ImageDraw
ROOT=Path(__file__).resolve().parents[1]
DST=ROOT/"src/optional_themes"
IDS=("frame","aurora","metro360")
LEGACY=("default","neongrid","wiiblue","pastel")
BUILTIN=("voltage","forcejedi","forcesith")
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def real(id,target):
    source=ROOT/"dist/qa_i18n_runtime"/f"{id}_pt-BR_menu.png"
    with Image.open(source) as im:
        assert im.size==(640,480)
        assert len(im.getcolors(maxcolors=2) or [])!=1
        im.convert("RGB").save(target,optimize=True)
if "--final" not in sys.argv:
    from render_aurora_case import render
    render()
    for id in IDS:
        meta=json.loads((DST/id/"theme.json").read_text())
        im=Image.new("RGB",(640,480),meta["colors"]["bg0"])
        d=ImageDraw.Draw(im);d.rectangle((12,12,627,467),outline=meta["colors"]["accent"],width=3)
        d.text((25,25),meta["name"],fill=meta["colors"]["text"])
        im.save(DST/id/"preview.png")
else:
    for id in IDS:
        real(id,DST/id/"preview.png")
    for id in BUILTIN:
        real(id,ROOT/"src/themes"/id/"preview.png")
    for id in LEGACY:
        real(id,ROOT/"src/theme_updates"/id/"preview.png")
    for id in IDS:
        target=ROOT/"src/theme_updates"/id
        target.mkdir(parents=True,exist_ok=True)
        for name in ("theme.json","preview.png"):
            shutil.copy2(DST/id/name,target/name)
assert {p.name for p in DST.iterdir() if p.is_dir()}==set(IDS)
index={}
for id in IDS:
    folder=DST/id
    names={"theme.json","preview.png"}
    assert {p.name for p in folder.iterdir() if p.is_file()}==names
    assert all(0<p.stat().st_size<=2097152 for p in folder.iterdir() if p.is_file())
    index[id]={n:sha(folder/n) for n in sorted(names)}
(DST/"index.json").write_text(json.dumps(index,indent=2)+"\n")
