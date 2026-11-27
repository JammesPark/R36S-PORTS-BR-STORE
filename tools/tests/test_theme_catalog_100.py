#!/usr/bin/env python3
"""Regressao: 100 temas do ROM STORE incorporados sem inventar compatibilidade."""
import json
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from audit_theme_catalog import audit

data = json.loads((ROOT / "game/catalog/es_themes.json").read_text(encoding="utf-8"))
themes = data["themes"]
assert len(themes) == 100, "Catalogo interno deve conter 100 temas unicos"
keys = [t["project_url"].rstrip("/").lower().removesuffix(".git") for t in themes]
assert len(keys) == len(set(keys)), "Repositorios duplicados"
ids = [t["id"] for t in themes]
assert len(ids) == len(set(ids)), "IDs duplicados"
assert all(isinstance(t.get("compat"), dict) for t in themes)
unknown = [t for t in themes if not t["compat"]]
assert len(unknown) == 42, "Revisar antes de alterar os 42 sem evidencia de compatibilidade"
missing_preview = [t for t in themes if not t.get("previews")]
assert len(missing_preview) == 6, "Revisar as seis previas pendentes sem criar imagens ficticias"
assert sum(bool(t.get("previews")) for t in themes) >= 90, "Cobertura de previas regrediu"
bad = [t for t in themes if t.get("download_unavailable")]
assert len(bad) == 1, "Reavaliar links indisponiveis antes de mudar o status"
assert bad[0]["download_audit"]["status"] == "missing"
problems, warnings, checks, _ = audit(data, online=False)
assert not problems, problems
assert not checks
print("THEME CATALOG 100: OK - sem duplicatas, links estruturados e compatibilidade honesta")
