#!/bin/bash
# build_cvchg.sh: fetch pinned open-source cvchg v2.6.0-beta.1, build a native
# cvchg.ko against the current out/gki build, and stage the cvchg companion
# payload that build_addon.sh merges into the Open-Source Add-on zip.
set -e
. "$(dirname "$0")/env.sh"
TAG=v2.6.0-beta.1
REV=4af2796c9dd6a2e9e32d787b327501b7dba137f3
ZIP_NAME="cvchg-universal-$TAG.zip"
ZIP_URL="https://github.com/aapplle/op13-cvchg/releases/download/$TAG/$ZIP_NAME"
ZIP_SHA=d26dee18181897861aaef05541601a433cc740c4274d37f0335e38fe6b66ee70
SRC_URL="https://raw.githubusercontent.com/aapplle/op13-cvchg/$REV/src/cvchg.c"
SRC_SHA=f00104fc18cd9a7999390618fc33f2c4a50be75be1f93c72695c279c40a2535c
CACHE=$ROOT/out/cvchg-cache
EXTRACT=$CACHE/extract
BUILD=$ROOT/out/cvchg-ko-build
PAYLOAD=$ROOT/out/addon-companions/cvchg
[ -f "$O/Module.symvers" ] || { echo "build_cvchg: build the GKI kernel first ($O/Module.symvers missing)"; exit 1; }
KREL=$(cat "$O/include/config/kernel.release")
mkdir -p "$CACHE"
if [ ! -f "$CACHE/$ZIP_NAME" ] || ! printf '%s  %s\n' "$ZIP_SHA" "$CACHE/$ZIP_NAME" | sha256sum -c - >/dev/null 2>&1; then
	curl -fsSL --retry 5 "$ZIP_URL" -o "$CACHE/$ZIP_NAME.tmp"
	printf '%s  %s\n' "$ZIP_SHA" "$CACHE/$ZIP_NAME.tmp" | sha256sum -c -
	mv -f "$CACHE/$ZIP_NAME.tmp" "$CACHE/$ZIP_NAME"
fi
if [ ! -f "$CACHE/cvchg.c" ] || ! printf '%s  %s\n' "$SRC_SHA" "$CACHE/cvchg.c" | sha256sum -c - >/dev/null 2>&1; then
	curl -fsSL --retry 5 "$SRC_URL" -o "$CACHE/cvchg.c.tmp"
	printf '%s  %s\n' "$SRC_SHA" "$CACHE/cvchg.c.tmp" | sha256sum -c -
	mv -f "$CACHE/cvchg.c.tmp" "$CACHE/cvchg.c"
fi
rm -rf "$EXTRACT" && mkdir -p "$EXTRACT"
unzip -qo "$CACHE/$ZIP_NAME" -d "$EXTRACT"
[ -f "$EXTRACT/bin/cvchg" ] && [ -f "$EXTRACT/cvchg.conf" ] || {
	echo "build_cvchg: $ZIP_NAME lacks bin/cvchg or cvchg.conf"; exit 1;
}
rm -rf "$BUILD" && mkdir -p "$BUILD"
cp -f "$CACHE/cvchg.c" "$BUILD/cvchg.c"
printf 'obj-m := cvchg.o\n' > "$BUILD/Kbuild"
"${KMAKE[@]}" M="$BUILD" modules > "$ROOT/out/cvchg-build.log" 2>&1 || {
	tail -40 "$ROOT/out/cvchg-build.log"
	echo "build_cvchg: cvchg.ko build FAILED"; exit 1;
}
[ -f "$BUILD/cvchg.ko" ] || { echo "build_cvchg: no cvchg.ko produced"; exit 1; }
llvm-strip --strip-debug "$BUILD/cvchg.ko"
VM=$(modinfo -F vermagic "$BUILD/cvchg.ko" | awk '{print $1}')
[ "$VM" = "$KREL" ] || { echo "build_cvchg: vermagic $VM does not match kernel release $KREL"; exit 1; }
rm -rf "$PAYLOAD"
mkdir -p "$PAYLOAD/bin/ko"
cp -f "$EXTRACT/bin/cvchg" "$PAYLOAD/bin/cvchg"
chmod 755 "$PAYLOAD/bin/cvchg"
cp -f "$EXTRACT/cvchg.conf" "$PAYLOAD/cvchg.conf"
cp -f "$BUILD/cvchg.ko" "$PAYLOAD/bin/cvchg.ko"
cp -f "$BUILD/cvchg.ko" "$PAYLOAD/bin/ko/cvchg-6.18.ko"
chmod 644 "$PAYLOAD/bin/cvchg.ko" "$PAYLOAD/bin/ko/cvchg-6.18.ko"
echo "build_cvchg: staged $PAYLOAD (tag=$TAG rev=$REV, vermagic=$VM, ko=$(stat -c %s "$PAYLOAD/bin/cvchg.ko") bytes)"
