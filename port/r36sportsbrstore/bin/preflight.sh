#!/bin/bash
# Read-only package check. Never moves, deletes or migrates user data.
set -eu
app=${1:?Pasta do aplicativo ausente}
fail() { echo "[Fase 1] $*" >&2; exit 1; }
[ -d "$app" ] && [ ! -L "$app" ] || fail "Pasta inválida."
[ "$(basename "$app")" = r36sportsbrstore ] || fail "Edição incorreta."
[ "$(readlink -f "$app")" = "$app" ] || fail "A pasta contém links."
ports=$(dirname "$app")
[ -f "$ports/R36S PORTS BR STORE EXPERIMENTAL.sh" ] && fail "Preserve o launcher antigo fora de ports antes de usar o ZIP."
[ -f "$app/PHASE1.txt" ] && [ -f "$app/runtime-files.sha256" ] || fail "Instalação antiga ou incompleta. Use uma pasta Experimental limpa."
[ -z "$(find "$app" -type l -print -quit)" ] || fail "Link encontrado na instalação; nada foi alterado."
command -v sha256sum >/dev/null || fail "sha256sum não está disponível."
(cd "$app" && sha256sum -c runtime-files.sha256 >/dev/null) || fail "Arquivo de programa não confere com o pacote."
# Refuse old program files. Mutable data stay in the Experimental namespace.
while IFS= read -r file; do
  rel=${file#"$app/"}
  case "$rel" in
    conf/*|tmp/*|logs/*|gravacoes/*|backups/*|update/*|configuracoes/*|relatorios/*|runtime-files.sha256|log.txt|senhas.txt|*_url.txt|catalog.json) continue ;;
  esac
  grep -Fqx -- "${rel}" <(sed 's/^[a-f0-9]*  //' "$app/runtime-files.sha256") || fail "Arquivo de versão diferente: $rel. Preserve a pasta antiga antes de extrair."
done < <(find "$app" -type f)
echo "[Fase 1] Instalação Experimental conferida."
