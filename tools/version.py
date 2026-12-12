#!/usr/bin/env python3
"""Controla o numero da versao do R36SPORTSBR STORE (sem dependencias externas).

Fonte principal: C.VERSION_NUM e C.VERSION em src/config.lua.
Outras referencias documentais sao sincronizadas no comando bump.

Uso:
  python3 tools/version.py get
  python3 tools/version.py check
  python3 tools/version.py bump patch --note "Descricao desta entrega"
  python3 tools/version.py bump minor --note "Descricao desta entrega"
"""
import argparse
import datetime
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CONFIG = ROOT / "src" / "config.lua"
READMES = [ROOT / "README.md", ROOT / "port/r36sportsbrstore" / "README.md"]
CHANGELOG = ROOT / "CHANGELOG.md"
LABEL = re.compile(r'(?m)^(C\.VERSION\s*=\s*L\(")([^"]+)("\))')
NUMBER = re.compile(r'(?m)^(C\.VERSION_NUM\s*=\s*")([^"]+)(")')
SEMVER = re.compile(r'^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)(-beta|-exp\.[1-9]\d*)?$')
STATUS = re.compile(r'(?m)^(\*\*Status:\*\*\s*versão\s+)(\S+)')



# A pagina principal deve apresentar apenas os tres downloads da mesma Release.
DOWNLOAD_BEGIN = "<!-- OFFICIAL_DOWNLOADS:BEGIN -->"
DOWNLOAD_END = "<!-- OFFICIAL_DOWNLOADS:END -->"
RELEASE_ROOT = "https://github.com/JammesPark/R36S-PORTS-BR-STORE/releases/download"
HISTORY_URL = "https://github.com/JammesPark/R36S-PORTS-BR-STORE-UPDATES/releases"


def download_table(version):
    url = f"{RELEASE_ROOT}/v{version}/"
    return "\n".join([
        DOWNLOAD_BEGIN,
        "| Pacote | Download |",
        "| --- | --- |",
        f"| 📦 Instalação completa {version} (com OTA) | [Baixar ZIP]({url}R36SPORTSBR_STORE_{version}.zip) |",
        f"| 🔧 UPDATE manual {version} (arquivos da loja) | [Baixar UPDATE.zip]({url}R36SPORTSBR_STORE_{version}_UPDATE.zip) |",
        f"| 📄 Instalador SH {version} | [Baixar SH]({url}INSTALAR_R36S_PORTS_BR_STORE.sh) |",
        f"| 🗂️ Versões anteriores | [Histórico oficial]({HISTORY_URL}) |",
        DOWNLOAD_END,
    ])


def sync_downloads(doc, version):
    if doc.count(DOWNLOAD_BEGIN) != 1 or doc.count(DOWNLOAD_END) != 1:
        raise ValueError("README.md: marcadores da tabela oficial ausentes ou duplicados")
    start = doc.index(DOWNLOAD_BEGIN)
    end = doc.index(DOWNLOAD_END) + len(DOWNLOAD_END)
    if end <= start:
        raise ValueError("README.md: marcadores da tabela oficial fora de ordem")
    return doc[:start] + download_table(version) + doc[end:]


def current():
    text = CONFIG.read_text(encoding="utf-8")
    labels = list(LABEL.finditer(text))
    numbers = list(NUMBER.finditer(text))
    if len(labels) != 1 or len(numbers) != 1:
        raise ValueError("src/config.lua: marcadores de versao ausentes ou duplicados")
    a, b = labels[0].group(2), numbers[0].group(2)
    if a != b or not SEMVER.fullmatch(b):
        raise ValueError("C.VERSION e C.VERSION_NUM devem ser iguais e ter formato x.y.z[-beta|-exp.N]")
    return b


def check():
    value = current()
    for path in READMES:
        doc = path.read_text(encoding="utf-8")
        matches = list(STATUS.finditer(doc))
        if len(matches) != 1 or matches[0].group(2) != value:
            raise ValueError(f"{path}: status nao coincide com a versao {value}")
    readme = READMES[0].read_text(encoding="utf-8")
    if sync_downloads(readme, value) != readme:
        raise ValueError("README.md: ZIP completo, UPDATE e SH devem apontar para a mesma Release " + value)
    log = CHANGELOG.read_text(encoding="utf-8")
    if f"## [{value}]" not in log:
        raise ValueError(f"CHANGELOG.md: falta a versao {value}")
    print(f"Versao consistente: {value}")
    return value


def bump(kind, note):
    if not note or not note.strip():
        raise ValueError("Informe --note com o resumo da nova entrega")
    old = check()
    match = SEMVER.fullmatch(old)
    major, minor, patch = (int(match.group(i)) for i in (1, 2, 3))
    suffix = match.group(4) or ""
    if kind == "exp":
        if not suffix.startswith("-exp."):
            raise ValueError("Inicialize explicitamente o ciclo Experimental antes de incrementar exp")
        suffix = "-exp." + str(int(suffix.split(".")[1]) + 1)
    elif kind == "patch":
        patch += 1
        if suffix.startswith("-exp."):
            suffix = "-exp.1"
    elif kind == "minor":
        minor, patch = minor + 1, 0
    elif kind == "major":
        major, minor, patch = major + 1, 0, 0
    else:
        raise ValueError(f"Incremento desconhecido: {kind}")
    new = f"{major}.{minor}.{patch}{suffix}"
    cfg = CONFIG.read_text(encoding="utf-8")
    cfg = LABEL.sub(lambda m: m.group(1) + new + m.group(3), cfg)
    cfg = NUMBER.sub(lambda m: m.group(1) + new + m.group(3), cfg)
    doc_versions = []
    for path in READMES:
        doc = path.read_text(encoding="utf-8")
        doc = STATUS.sub(lambda m: m.group(1) + new, doc)
        if path == READMES[0]:
            doc = sync_downloads(doc, new)
        doc_versions.append((path, doc))
    log = CHANGELOG.read_text(encoding="utf-8")
    if f"## [{new}]" in log:
        raise ValueError(f"CHANGELOG.md ja contem {new}")
    date = datetime.date.today().isoformat()
    new_entry = f"## [{new}] - {date}\n\n- {note.strip()}\n\n"
    anchor = "# Histórico de versões\n\n"
    if anchor not in log:
        raise ValueError("CHANGELOG.md: cabecalho esperado nao encontrado")
    log = log.replace(anchor, anchor + new_entry, 1)
    CONFIG.write_text(cfg, encoding="utf-8")
    for path, content in doc_versions:
        path.write_text(content, encoding="utf-8")
    CHANGELOG.write_text(log, encoding="utf-8")
    check()
    print(f"{old} -> {new}")
    return new


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("command", choices=("get", "check", "bump"))
    ap.add_argument("kind", nargs="?", choices=("exp", "patch", "minor", "major"))
    ap.add_argument("--note", help="Descricao da entrega; obrigatoria ao incrementar")
    args = ap.parse_args()
    try:
        if args.command == "get":
            print(current())
        elif args.command == "check":
            check()
        else:
            if not args.kind:
                ap.error("bump exige exp, patch, minor ou major")
            bump(args.kind, args.note)
    except (ValueError, OSError) as err:
        ap.exit(1, f"Erro de versao: {err}\n")


if __name__ == "__main__":
    main()
