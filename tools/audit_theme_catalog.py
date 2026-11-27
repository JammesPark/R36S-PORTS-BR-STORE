#!/usr/bin/env python3
"""Audita os temas internos, sem modificar o catalogo nem publicar releases.

Padrao: verifica estrutura e classificacoes offline.
--online: consulta GitHub API para verificar se repositorios e branches existem.
Resultados de rede desconhecidos nao sao tratados como sucesso.
"""
import argparse
import json
import re
import sys
import time
import urllib.error
import urllib.request
import urllib.parse
from collections import Counter
from pathlib import Path

CATALOG = Path("game/catalog/es_themes.json")
DOWNLOAD = re.compile(
    r"^https://github\.com/([A-Za-z0-9_.-]+)/([A-Za-z0-9_.-]+)/archive/(?:refs/heads/([A-Za-z0-9_./-]+)|HEAD)\.zip$"
)
ALLOWED = {"arkos", "darkos", "darkosre", "amberelec", "rocknix", "knulli", "jelos", "batocera"}
STATES = {"testado", "compativel", "experimental"}

def check_online(owner, repo, branch):
    if branch is None:
        url = "https://api.github.com/repos/{}/{}".format(owner, repo)
    else:
        url = "https://api.github.com/repos/{}/{}/branches/{}".format(owner, repo, urllib.parse.quote(branch, safe=""))
    req = urllib.request.Request(url, headers={
        "Accept": "application/vnd.github+json",
        "User-Agent": "R36S-PORTS-BR-STORE-Experimental-Audit",
    })
    for retry in range(2):
        try:
            with urllib.request.urlopen(req, timeout=12) as resp:
                return ("ok", resp.status) if resp.status == 200 else ("unknown", resp.status)
        except urllib.error.HTTPError as exc:
            if exc.code == 404:
                return "missing", exc.code
            if exc.code in (403, 429):
                return "unknown", exc.code
            if retry:
                return "unknown", exc.code
        except (urllib.error.URLError, TimeoutError, OSError):
            if retry:
                return "unknown", "network"
        time.sleep(1)
    return "unknown", "network"

def audit(catalog, online=False):
    problems, warnings, checks, seen = [], [], [], set()
    statuses = {}
    for index, item in enumerate(catalog.get("themes", []), 1):
        ident = item.get("id", "index-" + str(index))
        url = item.get("download_url", "")
        match = DOWNLOAD.fullmatch(url)
        if not match:
            problems.append((ident, "link ZIP GitHub invalido ou nao suportado"))
        else:
            owner, repo, branch = match.groups()
            if branch is not None and (branch.startswith("/") or branch.endswith("/") or ".." in branch.split("/")):
                problems.append((ident, "branch insegura"))
            if item.get("project_url", "").rstrip("/").lower() != "https://github.com/{}/{}".format(owner, repo).lower():
                problems.append((ident, "projeto e download divergentes"))
            if online:
                state, code = check_online(owner, repo, branch)
                checks.append((ident, state, code))
                if state == "missing":
                    problems.append((ident, "repositorio ou branch nao encontrado (404)"))
                elif state == "unknown":
                    warnings.append((ident, "sem confirmacao online: " + str(code)))
        if ident in seen:
            problems.append((ident, "ID duplicado"))
        seen.add(ident)
        compatibility = item.get("compat")
        if not isinstance(compatibility, dict):
            problems.append((ident, "campo compat deve ser um objeto"))
        elif not compatibility:
            warnings.append((ident, "compatibilidade nao verificada; instalacao bloqueada"))
        else:
            for os_id, state in compatibility.items():
                if os_id not in ALLOWED or state not in STATES:
                    problems.append((ident, "status de SO invalido: " + str(os_id)))
                statuses.setdefault(os_id, Counter())[state] += 1
        digest = item.get("sha256")
        if digest is not None and not re.fullmatch("[0-9a-fA-F]{64}", str(digest)):
            problems.append((ident, "SHA-256 malformado"))
        if not digest:
            warnings.append((ident, "sem SHA-256 no catalogo"))
        if item.get("download_unavailable"):
            warnings.append((ident, "link marcado indisponivel; instalacao bloqueada"))
        if not item.get("preview"):
            warnings.append((ident, "sem previa"))
    return problems, warnings, checks, statuses

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--online", action="store_true")
    ap.add_argument("--report", default="")
    args = ap.parse_args()
    catalog = json.loads(CATALOG.read_text(encoding="utf-8"))
    errors, warnings, checks, statuses = audit(catalog, args.online)
    report = {
        "total": len(catalog.get("themes", [])), "online": args.online,
        "errors": [{"id": x, "issue": issue} for x, issue in errors],
        "warnings": [{"id": x, "issue": issue} for x, issue in warnings],
        "checks": [{"id": x, "status": status, "http": code} for x, status, code in checks],
        "compatibility_claims": {key: dict(counter) for key, counter in statuses.items()},
        "note": "Compatibilidade declarada nao equivale a teste fisico no R36S.",
    }
    body = json.dumps(report, ensure_ascii=False, indent=2)
    if args.report:
        Path(args.report).write_text(body + "\n", encoding="utf-8")
    print("THEMES AUDIT: {} temas, {} erros, {} avisos, {} consultas online".format(
        report["total"], len(errors), len(warnings), len(checks)))
    for entry in errors:
        print("ERROR:", *entry)
    for entry in warnings[:8]:
        print("WARN:", *entry)
    if args.online:
        counts = Counter(x[1] for x in checks)
        print("ONLINE:", dict(counts))
    return 1 if errors else 0

if __name__ == "__main__":
    sys.exit(main())
