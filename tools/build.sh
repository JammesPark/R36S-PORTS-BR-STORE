#!/bin/sh
# Adaptado de tools/build.sh do R36S PORT HUB, por Lag do Lira (GPL-3.0).
# Reconstroi a versao da R36SPORTSBR STORE somente na pasta build/.
# Uso: sh tools/build.sh [--dev]  (--dev inclui game/dev/)
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
OUT="$ROOT/build"
case "${1:-}" in
  ""|--dev) ;;
  *) echo "Uso: sh tools/build.sh [--dev]" >&2; exit 2 ;;
esac
for cmd in zip python3 cp; do
  command -v "$cmd" >/dev/null 2>&1 || { echo "Dependencia ausente: $cmd" >&2; exit 1; }
done
test -f "$ROOT/game/main.lua"
test -f "$ROOT/game/config.lua"
test -f "$ROOT/R36S PORTS BR STORE.sh"
test -d "$ROOT/r36sportsbrstore"
mkdir -p "$OUT"
rm -rf "$OUT/ports"
mkdir -p "$OUT/ports/r36sportsbrstore"
cp -a "$ROOT/r36sportsbrstore/." "$OUT/ports/r36sportsbrstore/"
cp "$ROOT/R36S PORTS BR STORE.sh" "$OUT/ports/"
cp "$ROOT/README.md" "$ROOT/NOTICE.md" "$ROOT/LICENSE" "$OUT/ports/"
rm -f "$OUT/ports/r36sportsbrstore/game.love"
if [ "${1:-}" = "--dev" ]; then
  ( cd "$ROOT/game" && zip -q -9 -n .ogg -r "$OUT/ports/r36sportsbrstore/game.love" . )
else
  ( cd "$ROOT/game" && zip -q -9 -n .ogg -r "$OUT/ports/r36sportsbrstore/game.love" . -x 'dev/*' )
fi
chmod +x "$OUT/ports/R36S PORTS BR STORE.sh"
for file in "$OUT/ports/r36sportsbrstore/bin/"*.sh "$OUT/ports/r36sportsbrstore/tools/"*.sh; do
  [ -f "$file" ] && chmod +x "$file"
done
python3 "$ROOT/tools/version.py" check
VERSION=$(python3 "$ROOT/tools/version.py" get)
python3 "$ROOT/tools/make_update.py" full "$OUT/ports"
PACKAGE="$OUT/R36SPORTSBR_STORE_$VERSION.zip"
rm -f "$PACKAGE"
( cd "$OUT/ports" && zip -q -9 -r "$PACKAGE" "R36S PORTS BR STORE.sh" r36sportsbrstore README.md NOTICE.md LICENSE update_manifest.json )
unzip -tq "$PACKAGE"
echo "Pacote: $PACKAGE"
