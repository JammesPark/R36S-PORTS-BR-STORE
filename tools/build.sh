#!/bin/sh
# Adaptado de tools/build.sh do R36S PORT HUB, por Lag do Lira (GPL-3.0).
# Reconstroi a versao da R36SPORTSBR STORE somente na pasta build/.
# Uso: sh tools/build.sh [--dev]  (--dev inclui src/dev/)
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
test -f "$ROOT/src/main.lua"
test -f "$ROOT/src/config.lua"
test -f "$ROOT/port/R36S PORTS BR STORE.sh"
test -d "$ROOT/port/r36sportsbrstore"
mkdir -p "$OUT"
rm -rf "$OUT/ports"
mkdir -p "$OUT/ports/r36sportsbrstore"
cp -a "$ROOT/port/r36sportsbrstore/." "$OUT/ports/r36sportsbrstore/"
if [ -n "${LOVE_COMPAT_DIR:-}" ]; then
  (cd "$LOVE_COMPAT_DIR" && sha256sum -c SHA256SUMS.txt)
  mkdir -p "$OUT/ports/r36sportsbrstore/runtime-compat/aarch64"
  cp "$LOVE_COMPAT_DIR"/libtheoradec.so.1 "$LOVE_COMPAT_DIR"/libogg.so.0 "$LOVE_COMPAT_DIR"/LICENSE-*.txt "$LOVE_COMPAT_DIR"/DEBIAN-PACKAGES.txt "$LOVE_COMPAT_DIR"/SHA256SUMS.txt "$OUT/ports/r36sportsbrstore/runtime-compat/aarch64/"
fi
cp "$ROOT/port/R36S PORTS BR STORE.sh" "$OUT/ports/"
cp "$ROOT/README.md" "$ROOT/NOTICE.md" "$ROOT/LICENSE" "$OUT/ports/"
rm -f "$OUT/ports/r36sportsbrstore/game.love"
if [ "${1:-}" = "--dev" ]; then
  ( cd "$ROOT/src" && zip -q -9 -n .ogg -r "$OUT/ports/r36sportsbrstore/game.love" . )
else
  ( cd "$ROOT/src" && zip -q -9 -n .ogg -r "$OUT/ports/r36sportsbrstore/game.love" . -x 'dev/*' )
fi
python3 "$ROOT/tools/package_hd_logos.py" "$OUT/ports/r36sportsbrstore/game.love"
chmod +x "$OUT/ports/R36S PORTS BR STORE.sh"
for file in "$OUT/ports/r36sportsbrstore/bin/"*.sh "$OUT/ports/r36sportsbrstore/tools/"*.sh; do
  [ -f "$file" ] && chmod +x "$file"
done
if [ -n "${ARIA2_BUNDLE_DIR:-}" ]; then
  (cd "$ARIA2_BUNDLE_DIR" && sha256sum -c aria2c-arm64.sha256)
  target="$OUT/ports/r36sportsbrstore"
  mkdir -p "$target/bin" "$target/licenses"
  cp "$ARIA2_BUNDLE_DIR/aria2c-arm64" "$ARIA2_BUNDLE_DIR/aria2c-arm64.sha256" "$target/bin/"
  cp "$ARIA2_BUNDLE_DIR/ARIA2-COPYING.txt" "$ARIA2_BUNDLE_DIR/ARIA2-BUILD.txt" "$target/licenses/"
  chmod 755 "$target/bin/aria2c-arm64"
fi
python3 "$ROOT/tools/version.py" check
VERSION=$(python3 "$ROOT/tools/version.py" get)
python3 "$ROOT/tools/make_update.py" full "$OUT/ports"
PACKAGE="$OUT/R36SPORTSBR_STORE_$VERSION.zip"
rm -f "$PACKAGE"
( cd "$OUT/ports" && zip -q -9 -r "$PACKAGE" "R36S PORTS BR STORE.sh" r36sportsbrstore README.md NOTICE.md LICENSE update_manifest.json )
unzip -tq "$PACKAGE"
echo "Pacote: $PACKAGE"
