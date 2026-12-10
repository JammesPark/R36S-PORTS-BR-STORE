#!/bin/sh
# Execute inside the official Alpine ARM64 image. Source is pinned independently
# of its download URL. No third-party precompiled aria2 binaries.
set -eu
[ "$(uname -m)" = aarch64 ]
apk add --no-cache build-base linux-headers pkgconf openssl-dev openssl-libs-static zlib-dev zlib-static expat-dev expat-static curl ca-certificates python3 binutils
mkdir -p /out
cd /tmp
curl -q --proto '=https' --proto-redir '=https' -fLsS --retry 2 --max-time 120 \
  -o aria2-1.37.0.tar.xz https://github.com/aria2/aria2/releases/download/release-1.37.0/aria2-1.37.0.tar.xz
printf '%s\n' '60a420ad7085eb616cb6e2bdf0a7206d68ff3d37fb5a956dc44242eb2f79b66b  aria2-1.37.0.tar.xz' | sha256sum -c -
cp aria2-1.37.0.tar.xz /out/
tar -xf aria2-1.37.0.tar.xz
cd aria2-1.37.0
# Reject downgrade of an HTTPS transfer, including absolute redirects to FTP.
python3 /recipe/patch_redirect.py src/Request.cc
# The store needs HTTPS only; omit P2P, Metalink and WebSocket support.
CXXFLAGS="-O2 -march=armv8-a" CFLAGS="-O2 -march=armv8-a" \
  ARIA2_STATIC=yes ./configure --disable-bittorrent --disable-metalink --disable-websocket --without-gnutls --with-openssl --with-libz --without-libxml2 --with-libexpat --without-libssh2 --without-libcares --without-sqlite3 --with-ca-bundle=/etc/ssl/certs/ca-certificates.crt
make -C lib -j2
make -C deps -j2
make -C src -j2
strip src/aria2c
# Ensure the exact upstream placeholder has been removed; never skip scanning the binary.
python3 -c 'from pathlib import Path; b=Path("src/aria2c").read_bytes(); assert b"HOST[:PORT] (optional HTTP scheme and user/password authentication)" in b; assert b"[http://][USER:PASSWORD@]HOST[:PORT]" not in b'
readelf -h src/aria2c | grep -q 'AArch64'
if readelf -l src/aria2c | grep -q INTERP; then exit 1; fi
if readelf -d src/aria2c | grep -q NEEDED; then exit 1; fi
OPENSSL_CONF=/dev/null OPENSSL_MODULES=/nonexistent src/aria2c --version > /out/aria2-version.txt
cat /out/aria2-version.txt
grep -q HTTPS /out/aria2-version.txt
if grep -E "^Enabled Features:.*(BitTorrent|Metalink)" /out/aria2-version.txt; then exit 1; fi
cp src/aria2c /out/aria2c-arm64
cp COPYING /out/ARIA2-COPYING.txt
{
  echo "Aria2 1.37.0; GPL-2.0-or-later; original source:"
  echo "https://github.com/aria2/aria2/releases/tag/release-1.37.0"
  echo "Source SHA256 60a420ad7085eb616cb6e2bdf0a7206d68ff3d37fb5a956dc44242eb2f79b66b"
  echo "ROM STORE patches: prevent HTTPS downgrade; legacy OpenSSL provider only for BitTorrent, which is disabled; clarify proxy help placeholder. Build recipe and patch in tools/aria2."
  echo "Alpine musl ARM64; APK package versions and source origins:"
  apk info -vv
  echo "Alpine corresponding package source: https://gitlab.alpinelinux.org/alpine/aports"
  cat /out/aria2-version.txt
} > /out/ARIA2-BUILD.txt
(cd /out && sha256sum aria2c-arm64 > aria2c-arm64.sha256)
