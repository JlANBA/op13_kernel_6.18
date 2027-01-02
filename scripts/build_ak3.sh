#!/bin/bash
# build_ak3.sh: package out/boot/boot-full.img's full Image (with zstd driver initramfs + built-in cmdline)
# into two AnyKernel3 zips:
#   1. AnyKernel3-OP13-<KVER>-Clean.zip   (boot Image only, untouched init_boot)
#   2. AnyKernel3-OP13-<KVER>-KSU-LKM.zip (boot Image + auto-patch init_boot with matched official KernelSU LKM)
set -e
ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT"

BOOT_FULL="$ROOT/out/boot/boot-full.img"
KSU_KO="$ROOT/out/ksu-lkm/android17-6.18_kernelsu.ko"
KSUD_BIN="$ROOT/tools/ksud-arm64"
# Default to the open-source 6.18/7.3 Kernel Add-on Module (no proprietary HMBird files);
# can be overridden locally via TUNING_ZIP=... for private builds.
OPEN_ADDON="$ROOT/out/6.18-Kernel-Addon-OpenSource-KSU.zip"
if [ -z "${TUNING_ZIP:-}" ] && [ -x "$ROOT/scripts/build_addon.sh" ]; then
	"$ROOT/scripts/build_addon.sh" > /dev/null
	TUNING_ZIP="$OPEN_ADDON"
else
	TUNING_ZIP="${TUNING_ZIP:-}"
fi
[ -f "$BOOT_FULL" ] || { echo "build_ak3: missing $BOOT_FULL"; exit 1; }
[ -d "$ROOT/tools/AnyKernel3" ] || { echo "build_ak3: missing tools/AnyKernel3"; exit 1; }

KVER=$(cat "$ROOT/out/gki/include/config/kernel.release" 2>/dev/null || echo "6.18-op13")
STAGE="$ROOT/out/ak3-stage"
rm -rf "$STAGE"
mkdir -p "$STAGE/unpack"

# Extract the exact full Image from boot-full.img (includes zstd initramfs-full.cpio + built-in cmdline)
python3 "$ROOT/src/mkbootimg/unpack_bootimg.py" --boot_img "$BOOT_FULL" --out "$STAGE/unpack" > /dev/null
[ -f "$STAGE/unpack/kernel" ] || { echo "build_ak3: unpack_bootimg failed to produce kernel"; exit 1; }

build_zip() {
	local variant=$1 label=$2 out_zip=$3 extra_script=$4
	local dir="$STAGE/ak3-$variant"
	rm -rf "$dir" && mkdir -p "$dir"
	cp -a "$ROOT/tools/AnyKernel3/META-INF" "$dir/"
	cp -a "$ROOT/tools/AnyKernel3/tools" "$dir/"
	cp -a "$ROOT/tools/AnyKernel3/LICENSE" "$dir/"
	cp "$STAGE/unpack/kernel" "$dir/Image"
	if [ -f "$ROOT/tools/ak3_avb_footer" ]; then
		cp "$ROOT/tools/ak3_avb_footer" "$dir/tools/ak3_avb_footer"
		chmod 755 "$dir/tools/ak3_avb_footer"
	fi

	if [ "$variant" = "ksu-lkm" ]; then
		cp "$KSUD_BIN" "$dir/tools/ksud"
		chmod 755 "$dir/tools/ksud"
		cp "$KSU_KO" "$dir/kernelsu.ko"
	fi

	local tuning_hook=""
	if [ -n "$TUNING_ZIP" ] && [ -f "$TUNING_ZIP" ]; then
		cp "$TUNING_ZIP" "$dir/k618_tuning.zip"
		tuning_hook='
### Install bundled 6.18/7.3 Kernel Add-on Module (only when KernelSU / module dir exists)
if [ -f "$AKHOME/k618_tuning.zip" ]; then
	_BUNDLED_PRIV=0
	unzip -l "$AKHOME/k618_tuning.zip" 2>/dev/null | grep -q "bin/k618_tuner" && _BUNDLED_PRIV=1
	_INSTALLED_PRIV=0
	if [ -f /data/adb/modules/k618_kernel_tuning/bin/k618_tuner ] || [ -f /data/adb/modules_update/k618_kernel_tuning/bin/k618_tuner ]; then
		_INSTALLED_PRIV=1
	fi
	if [ "$_BUNDLED_PRIV" -eq 0 ] && [ "$_INSTALLED_PRIV" -eq 1 ]; then
		ui_print " ";
		if is_zh; then ui_print "检测到已安装私用版附加模块，跳过开源版覆盖！"; else ui_print "Personal Add-on detected; skipping OpenSource overwrite!"; fi;
	elif [ -x /data/adb/ksud ]; then
		ui_print " ";
		if is_zh; then ui_print "正在安装内置 6.18/7.3 内核附加模块..."; else ui_print "Installing bundled 6.18/7.3 Kernel Add-on Module..."; fi;
		rm -rf /data/adb/modules/op16_hmbird_plugin 2>/dev/null;
		rm -f "$AKHOME/.ksu_rc";
		( /data/adb/ksud module install "$AKHOME/k618_tuning.zip" 2>&1; echo $? > "$AKHOME/.ksu_rc" ) | while IFS= read -r _line; do
			ui_print "${_line:- }";
		done;
		if [ "$(cat "$AKHOME/.ksu_rc" 2>/dev/null)" = "0" ]; then
			if is_zh; then ui_print "6.18/7.3 内核附加模块已通过 ksud 安装！"; else ui_print "6.18/7.3 Kernel Add-on Module installed via ksud!"; fi;
		else
			if is_zh; then ui_print "警告：ksud 模块安装返回非零状态"; else ui_print "Warning: ksud module install returned non-zero"; fi;
		fi;
		rm -f "$AKHOME/.ksu_rc";
	elif [ -d /data/adb/modules ]; then
		ui_print " ";
		if is_zh; then ui_print "正在解压内置 6.18/7.3 内核附加模块..."; else ui_print "Extracting bundled 6.18/7.3 Kernel Add-on Module..."; fi;
		MODID=$(unzip -p "$AKHOME/k618_tuning.zip" module.prop 2>/dev/null | sed -n "s/^id=//p" | tr -d "\r\n");
		[ -n "$MODID" ] || MODID=k618_kernel_addon;
		MODDIR="/data/adb/modules/$MODID";
		rm -rf "$MODDIR" && mkdir -p "$MODDIR";
		unzip -oq "$AKHOME/k618_tuning.zip" -x "META-INF/*" -d "$MODDIR";
		chmod 644 "$MODDIR/module.prop" "$MODDIR/sepolicy.rule" 2>/dev/null;
		chmod 755 "$MODDIR/service.sh" "$MODDIR/bin/"* 2>/dev/null;
		if is_zh; then ui_print "6.18/7.3 内核附加模块已解压到 $MODDIR！"; else ui_print "6.18/7.3 Kernel Add-on Module extracted to $MODDIR!"; fi;
	fi;
fi;
'
	fi

	cat > "$dir/anykernel.sh" <<EOF
### AnyKernel3 Ramdisk Mod Script
## osm0sis @ xda-developers

### AnyKernel setup
# global properties
properties() { '
kernel.string=OnePlus 13 GKI $KVER ($label)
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
BLOCK=boot;
IS_SLOT_DEVICE=1;
RAMDISK_COMPRESSION=auto;
PATCH_VBMETA_FLAG=auto;

# import functions/variables and setup patching - see for reference (DO NOT REMOVE)
. tools/ak3-core.sh;

# Unified language detection: 4-property fallback chain (zh* -> Chinese, else English)
is_zh() {
	local loc prop
	for prop in persist.sys.locale persist.sys.language ro.product.locale ro.product.locale.language; do
		loc="\$(getprop \$prop 2>/dev/null)"
		[ -n "\$loc" ] || continue
		case "\$loc" in
			zh*|ZH*) return 0 ;;
			*) return 1 ;;
		esac
	done
	return 1
}

# Block flashing in Recovery (must be flashed in Android via Kernel Flasher)
if [ "\$(getprop sys.boot_completed 2>/dev/null)" != "1" ] || [ -f /sbin/recovery ] || [ -f /system/bin/recovery ]; then
	if is_zh; then
		abort "已禁用 Recovery 刷入！请在 Android 中使用 Kernel Flasher 刷入此 zip。";
	else
		abort "Recovery flashing is disabled! Please flash this zip in Android using Kernel Flasher.";
	fi;
fi;

# Preserve stock boot AVB2 properties (os_version / security_patch / fingerprint) across OTA updates
if [ -x "\$AKHOME/tools/ak3_avb_footer" ] && [ -e "\$BLOCK" ]; then
	"\$AKHOME/tools/ak3_avb_footer" extract "\$BLOCK" "\$AKHOME/orig_avb.props" 2>/dev/null || true;
fi;

# boot install (GKI boot partition has no ramdisk; kernel Image carries zstd driver layer + cmdline)
split_boot;
flash_boot;

# Rebuild valid AVB2 hash footer with original ROM's os_version / security_patch / fingerprint
if [ -x "\$AKHOME/tools/ak3_avb_footer" ] && [ -f "\$AKHOME/boot-new.img" ] && [ -e "\$BLOCK" ]; then
	if "\$AKHOME/tools/ak3_avb_footer" apply "\$BLOCK" "\$AKHOME/boot-new.img" "\$AKHOME/orig_avb.props"; then
		if is_zh; then ui_print "已在 \$BLOCK 上保留 AVB2 hash footer！"; else ui_print "Preserved AVB2 hash footer on \$BLOCK!"; fi;
	else
		if is_zh; then ui_print "警告：未能保留 \$BLOCK 上的 AVB2 footer"; else ui_print "Warning: failed to preserve AVB2 footer on \$BLOCK"; fi;
	fi;
fi;
## end boot install
$extra_script
$tuning_hook
EOF

	rm -f "$out_zip"
	(cd "$dir" && zip -r9 -q "$out_zip" .)
	ls -lh "$out_zip"
}

OUT_CLEAN="$ROOT/out/AnyKernel3-OP13-$KVER-Clean.zip"
build_zip "clean" "Clean / NoMount + tmpfs xattr + Gamepad FF" "$OUT_CLEAN" ""

if [ -f "$KSU_KO" ] && [ -f "$KSUD_BIN" ]; then
	KSU_HOOK='
### Official KernelSU LKM init_boot auto-patch
ui_print " ";
if is_zh; then ui_print "正在使用匹配的官方 KernelSU LKM 修补当前 init_boot..."; else ui_print "Patching active init_boot with matched official KernelSU LKM..."; fi;
chmod 755 "$AKHOME/tools/ksud" "$AKHOME/tools/magiskboot" 2>/dev/null;
if PATH="$AKHOME/tools:$PATH" "$AKHOME/tools/ksud" boot-patch \
	--module "$AKHOME/kernelsu.ko" \
	--partition init_boot \
	--kmi android17-6.18 \
	--flash; then
	if is_zh; then ui_print "init_boot 已成功修补并刷入官方 KernelSU LKM！"; else ui_print "init_boot patched and flashed with official KernelSU LKM!"; fi;
else
	if is_zh; then abort "KernelSU LKM 修补 init_boot 失败！boot 已刷入，请手动修补 init_boot。"; else abort "Failed to patch init_boot with KernelSU LKM! boot was flashed; please patch init_boot manually."; fi;
fi;
'
	OUT_KSU="$ROOT/out/AnyKernel3-OP13-$KVER-KSU-LKM.zip"
	build_zip "ksu-lkm" "KSU-LKM / NoMount + tmpfs xattr + Gamepad FF" "$OUT_KSU" "$KSU_HOOK"
else
	echo "build_ak3: skipping KSU-LKM zip (missing $KSU_KO or $KSUD_BIN)"
fi

rm -rf "$STAGE"
