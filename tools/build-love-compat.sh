#!/bin/bash
# Prepare only the two codec SONAMEs from the signed Debian stable-oldstable
# package index; no changes to the target firmware or shared PortMaster.
set -euo pipefail
out=$(realpath -m "$1")
mkdir -p "$out"
docker run --rm -v "$out:/out" debian:bookworm-slim bash -euxc '
  dpkg --add-architecture arm64
  apt-get update
  cd /tmp
  apt-get download libtheora0:arm64 libogg0:arm64
  mkdir unpack
  for f in ./*.deb; do dpkg-deb -x "$f" unpack; done
  d=unpack/usr/lib/aarch64-linux-gnu
  cp -L "$d/libtheoradec.so.1" "$d/libogg.so.0" /out/
  cp -L unpack/usr/share/doc/libtheora0/copyright /out/LICENSE-libtheora.txt
  cp -L unpack/usr/share/doc/libogg0/copyright /out/LICENSE-libogg.txt
  dpkg-deb -f ./libtheora0*.deb Package Version Architecture > /out/DEBIAN-PACKAGES.txt
  dpkg-deb -f ./libogg0*.deb Package Version Architecture >> /out/DEBIAN-PACKAGES.txt
  cd /out
  sha256sum libtheoradec.so.1 libogg.so.0 > SHA256SUMS.txt
'
for f in "$out"/lib*.so.*; do
  readelf -h "$f" | grep -q 'AArch64'
  readelf -d "$f" | grep -F "$(basename "$f")"
done
(cd "$out" && sha256sum -c SHA256SUMS.txt)
