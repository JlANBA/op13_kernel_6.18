#!/bin/bash
# build_addon.sh: package the open-source 6.18/7.3 Kernel Add-on Module (no proprietary HMBird files),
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
# Keep WebUI badge and installer banner version in sync with module.prop
ADDON_VER="$(sed -n 's/^version=//p' "$STAGE/module.prop" | head -n 1)"
if [ -n "$ADDON_VER" ]; then
	sed -i "s|<span class=\"badge\">v[0-9.]*</span>|<span class=\"badge\">${ADDON_VER}</span>|g" "$STAGE/webroot/index.html"
	sed -i "s|6\.18/7\.3 内核附加模块 v[0-9.]*|6.18/7.3 内核附加模块 ${ADDON_VER}|g; s|6\.18/7\.3 Kernel Add-on Module v[0-9.]*|6.18/7.3 Kernel Add-on Module ${ADDON_VER}|g" "$STAGE/customize.sh"
fi
for comp in cvchg uvctl; do
	if [ -d "$OUT/addon-companions/$comp" ]; then
		rm -rf "$STAGE/$comp"
		cp -a "$OUT/addon-companions/$comp" "$STAGE/$comp"
	fi
done
(cd "$STAGE" && zip -qr "$ZIP" .)
rm -rf "$STAGE"
ls -lh "$ZIP"
