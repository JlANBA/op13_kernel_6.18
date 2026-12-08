#!/bin/bash
# build_ak3.sh: package out/boot-full.img's full Image (with zstd driver initramfs + cmdline) into AnyKernel3 zip.
set -e
ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT"

BOOT_FULL="$ROOT/out/boot/boot-full.img"
[ -f "$BOOT_FULL" ] || { echo "build_ak3: missing $BOOT_FULL"; exit 1; }
[ -d "$ROOT/tools/AnyKernel3" ] || { echo "build_ak3: missing tools/AnyKernel3"; exit 1; }

KVER=$(cat "$ROOT/out/gki/include/config/kernel.release" 2>/dev/null || echo "6.18-op13")
STAGE="$ROOT/out/ak3-stage"
rm -rf "$STAGE"
mkdir -p "$STAGE/unpack" "$STAGE/ak3"

# Extract the exact full Image from boot-full.img (includes zstd initramfs-full.cpio + built-in cmdline)
python3 "$ROOT/src/mkbootimg/unpack_bootimg.py" --boot_img "$BOOT_FULL" --out "$STAGE/unpack" > /dev/null
[ -f "$STAGE/unpack/kernel" ] || { echo "build_ak3: unpack_bootimg failed to produce kernel"; exit 1; }

# Copy AnyKernel3 skeleton (excluding .git, .github, README.md)
cp -a "$ROOT/tools/AnyKernel3/META-INF" "$STAGE/ak3/"
cp -a "$ROOT/tools/AnyKernel3/tools" "$STAGE/ak3/"
cp -a "$ROOT/tools/AnyKernel3/LICENSE" "$STAGE/ak3/"
cp "$STAGE/unpack/kernel" "$STAGE/ak3/Image"

cat > "$STAGE/ak3/anykernel.sh" <<EOF
### AnyKernel3 Ramdisk Mod Script
## osm0sis @ xda-developers

### AnyKernel setup
# global properties
properties() { '
kernel.string=OnePlus 13 GKI $KVER (NoMount + tmpfs xattr + Gamepad FF + scx)
do.devicecheck=0
do.modules=0
do.systemless=1
do.cleanup=1
do.cleanuponabort=0
device.name1=dodge
device.name2=PJZ110
device.name3=CPH2653
device.name4=CPH2655
device.name5=OP5D0DL1
supported.versions=
supported.patchlevels=
supported.vendorpatchlevels=
'; } # end properties

### AnyKernel install
## boot shell variables
block=boot;
is_slot_device=1;
ramdisk_compression=auto;
patch_vbmeta_flag=auto;

# import functions/variables and setup patching - see for reference (DO NOT REMOVE)
. tools/ak3-core.sh;

# boot install (GKI boot partition has no ramdisk; kernel Image carries zstd driver layer + cmdline)
split_boot;
flash_boot;
## end boot install
EOF

OUT_ZIP="$ROOT/out/AnyKernel3-OP13-$KVER.zip"
rm -f "$OUT_ZIP"
(cd "$STAGE/ak3" && zip -r9 -q "$OUT_ZIP" .)
rm -rf "$STAGE"
ls -lh "$OUT_ZIP"
