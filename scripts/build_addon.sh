#!/bin/bash
# build_addon.sh: package the open-source 6.18 Kernel Add-on Module (no proprietary HMBird files)
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="$ROOT/addon/k618_addon"
OUT="$ROOT/out"
ZIP="$OUT/6.18-Kernel-Addon-OpenSource-KSU.zip"

mkdir -p "$OUT"
rm -f "$ZIP"
(cd "$SRC" && zip -qr "$ZIP" .)
ls -lh "$ZIP"
