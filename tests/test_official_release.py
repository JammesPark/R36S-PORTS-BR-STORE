import hashlib, io, json, sys, zipfile
from pathlib import Path
root=Path(__file__).resolve().parents[1]
src=root/"src"
cfg=(src/"config.lua").read_text()
assert 'C.VERSION_NUM = "0.7.2-beta"' in cfg
assert 'C.EXPERIMENTAL = false' in cfg
assert 'R36S-PORTS-BR-STORE-UPDATES/main/update.json' in cfg
assert 't.identity = "r36sportsbrstore"' in (src/"conf.lua").read_text()
assert {p.name for p in (src/"themes").iterdir() if p.is_dir()}=={"voltage","forcejedi","forcesith"}
assert json.loads((src/"themes/voltage/theme.json").read_text())["name"]=="Surge Edition"
assert 'DEFAULT = "voltage"' in (src/"core/themes.lua").read_text()
assert {p.name for p in (src/"optional_themes").iterdir() if p.is_dir()}=={"frame","aurora","metro360"}
if len(sys.argv)>1:
    with zipfile.ZipFile(sys.argv[1]) as z:
        assert z.testzip() is None
        m=json.loads(z.read("update_manifest.json"))
        assert m["version"]=="0.7.2-beta"
        assert m["name"]=="R36S PORTS BR STORE"
        assert "R36S PORTS BR STORE.sh" in z.namelist()
        for f in m["files"]:
            data=z.read(f["path"])
            assert len(data)==f["size"] and hashlib.sha256(data).hexdigest()==f["sha256"],f["path"]
        with zipfile.ZipFile(io.BytesIO(z.read("r36sportsbrstore/game.love"))) as g:
            assert g.testzip() is None
            assert json.loads(g.read("themes/voltage/theme.json"))["id"]=="voltage"
            assert not any(n.startswith(("themes/rebel/","optional_themes/windowsxp/","optional_themes/windows7/","optional_themes/windowsvista/","optional_themes/ubuntu/","qa_casefixtures/")) for n in g.namelist())
print("PASS official identity, themes and package integrity")
