#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-only
set -eu
cd "$(dirname "$0")"
if ! command -v love >/dev/null 2>&1; then
  echo "ERRO: runtime LÖVE 11.x nao encontrado neste sistema." >&2
  exit 1
fi
exec love "./R36SPORTSBR_STORE_HUB_0.0.4-beta.love"
