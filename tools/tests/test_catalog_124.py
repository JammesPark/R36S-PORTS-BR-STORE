#!/usr/bin/env python3
"""Testa apenas o catálogo da branch Experimental, sem internet e sem OTA."""
import json
import re
from pathlib import Path

root = Path(__file__).resolve().parents[2]
catalog = json.loads((root / "game/catalog/catalog.json").read_text(encoding="utf-8"))
manifest = json.loads((root / "services/ports-covers-worker/catalogo_capas.json").read_text(encoding="utf-8"))
ports = catalog["ports"]
assert len(ports) == 136, "Esperado 136 ports do acervo próprio"
assert len({p["id"] for p in ports}) == 136, "IDs duplicados"
assert len({p["download_url"] for p in ports}) == 136, "URLs .7z duplicadas"
assert len(manifest["covers"]) == manifest["total"] == 136, "Manifesto R2 desatualizado"
assert {p["cover"] for p in ports} == {p["source"] for p in manifest["covers"]}, "Capas nao correspondem ao catalogo"
categories = {c["id"] for c in catalog["categories"]}
names = [p["name"] for p in ports]
assert len({name.casefold() for name in names}) == 136, "Nomes duplicados"
assert names.count("Descent") == 1
assert not any("(arquivo " in name for name in names)
assert "Descent 2" in names and "Descent 3" in names
assert len([p for p in ports if p["id"].startswith("descent-179")]) == 1, "Descent deve ter somente uma entrada"
new = [p for p in ports if p.get("added") == "2026-11-27"]
assert len(new) == 34, "Esperado 20 novos ports na rodada"
for p in ports:
    assert p["category"] in categories, (p["id"], "categoria invalida")
    assert p["section"] == "games", p["id"]
    assert p["short"].strip() and p["description"].strip(), ("descricao ausente", p["id"])
    assert p.get("size_bytes", 0) > 0, p["id"]
    assert p["download_url"].startswith("https://archive.org/download/") and p["download_url"].endswith(".7z"), p["id"]
    assert p["cover"].startswith("https://archive.org/download/") and p["cover"].lower().endswith((".png", ".jpg", ".webp")), p["id"]
    if p.get("sha256"):
        assert re.fullmatch(r"[0-9a-f]{64}", p["sha256"]), p["id"]
    if p.get("md5"):
        assert re.fullmatch(r"[0-9a-f]{32}", p["md5"]), p["id"]
    assert p.get("source_page", "").startswith("https://archive.org/details/"), p["id"]

config = (root / "game/config.lua").read_text(encoding="utf-8")
loader = (root / "game/core/catalog.lua").read_text(encoding="utf-8")
assert "C.EXPERIMENTAL_CATALOG_LOCAL = true" in config
assert 'love.filesystem.read("catalog/catalog.json")' in loader
assert 'current_source() == "r36sbr"' in loader
assert 'C.LIRA_CATALOG_URL = ' in config, "Fonte Lira nao pode ser removida"
print("CATALOGO EXPERIMENTAL: OK - 136 ports, 34 novos, 102 antigos preservados, 136 capas registradas")
