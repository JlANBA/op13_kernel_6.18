#!/bin/bash
# build_addon.sh: package the open-source 6.18 Kernel Add-on Module (no proprietary HMBird files),
# merging companion payloads staged under out/addon-companions (cvchg by build_cvchg.sh, uvctl)
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="$ROOT/addon/k618_addon"
OUT="$ROOT/out"
ZIP="$OUT/6.18-Kernel-Addon-OpenSource-KSU.zip"
STAGE="$OUT/addon-stage"

mkdir -p "$OUT"
rm -rf "$STAGE" "$ZIP"
cp -a "$SRC" "$STAGE"
for comp in cvchg uvctl; do
	if [ -d "$OUT/addon-companions/$comp" ]; then
		rm -rf "$STAGE/$comp"
		cp -a "$OUT/addon-companions/$comp" "$STAGE/$comp"
	fi
done
(cd "$STAGE" && zip -qr "$ZIP" .)
rm -rf "$STAGE"
ls -lh "$ZIP"
