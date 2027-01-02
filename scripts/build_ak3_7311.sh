#!/bin/bash
# build_ak3_7311.sh: package out/boot-<VARIANT>/AnyKernel3-OP13-<REL>.zip from boot-full.img
# Aligned with op13_kernel_6.18/scripts/build_ak3.sh (bilingual zh/en UI, Recovery guard,
# AVB2 footer preservation, official KernelSU-LKM init_boot auto-patch, and ksud Add-on install).
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT=$PWD
VARIANT=${VARIANT:-release}
B=$ROOT/out/boot-$VARIANT
FULL=$B/boot-full.img
AK=$ROOT/src/AnyKernel3
AK64=$ROOT/src/AnyKernel3-arm64
K618_TOOLS=${K618_TOOLS:-$ROOT/tools}

[ -f "$FULL" ] || { echo "build_ak3_7311: missing $FULL"; exit 1; }
ST=$B/ak3-stage
rm -rf "$ST" && mkdir -p "$ST/unpack" "$ST/zip/tools"
python3 "$ROOT/src/mkbootimg/unpack_bootimg.py" --boot_img "$FULL" --out "$ST/unpack" > /dev/null
K=$ST/unpack/kernel
[ -s "$K" ] || { echo "build_ak3_7311: no kernel in $FULL"; exit 1; }
REL=$(grep -aom1 'Linux version 7\.3\.[^ ]*' "$K" | cut -d' ' -f3)
[ -n "$REL" ] || { echo "build_ak3_7311: $FULL's kernel is not a 7.3 kernel"; exit 1; }
OUT=$B/AnyKernel3-OP13-$REL.zip

Z=$ST/zip
cp -a "$AK/META-INF" "$AK/LICENSE" "$Z/"
cp "$AK/tools/ak3-core.sh" "$Z/tools/"
for t in busybox magiskboot magiskpolicy fec httools_static lptools_static snapshotupdater_static; do
    f=$AK64/$t
    [ -f "$f" ] || { echo "build_ak3_7311: missing arm64 $t"; exit 1; }
    [ "$(od -An -tx1 -N5 "$f" | tr -d ' \n')" = 7f454c4602 ] && [ "$(od -An -tx1 -j18 -N2 "$f" | tr -d ' \n')" = b700 ] \
        || { echo "build_ak3_7311: $t is not an arm64 binary"; exit 1; }
    cp "$f" "$Z/tools/$t"
done
if [ -f "$K618_TOOLS/ak3_avb_footer" ]; then
    cp "$K618_TOOLS/ak3_avb_footer" "$Z/tools/ak3_avb_footer"
fi
chmod 755 "$Z/tools/"*
cp "$K" "$Z/Image"

LABEL="Clean / BORE 7.1.0r2 + OP16 + NoMount"
KSU_HOOK=""
KSUD_BIN="$K618_TOOLS/ksud-arm64"
if [ -n "${KSU_LKM_KO:-}" ] && [ -f "$KSU_LKM_KO" ] && [ -f "$KSUD_BIN" ]; then
    LABEL="KSU-LKM / BORE 7.1.0r2 + OP16 + HMBird II + NoMount"
    cp "$KSUD_BIN" "$Z/tools/ksud"
    chmod 755 "$Z/tools/ksud"
    cp "$KSU_LKM_KO" "$Z/kernelsu.ko"
    KSU_HOOK='
### Official KernelSU LKM init_boot auto-patch (android18-7.3)
ui_print " ";
if is_zh; then ui_print "正在使用匹配的官方 KernelSU LKM 修补当前 init_boot (android18-7.3)..."; else ui_print "Patching active init_boot with matched official KernelSU LKM (android18-7.3)..."; fi;
chmod 755 "$AKHOME/tools/ksud" "$AKHOME/tools/magiskboot" 2>/dev/null;
if PATH="$AKHOME/tools:$PATH" "$AKHOME/tools/ksud" boot-patch \
	--module "$AKHOME/kernelsu.ko" \
	--partition init_boot \
	--kmi android18-7.3 \
	--flash; then
	if is_zh; then ui_print "init_boot 已成功修补并刷入官方 KernelSU LKM！"; else ui_print "init_boot patched and flashed with official KernelSU LKM!"; fi;
else
	if is_zh; then abort "KernelSU LKM 修补 init_boot 失败！boot 已刷入，请手动修补 init_boot。"; else abort "Failed to patch init_boot with KernelSU LKM! boot was flashed; please patch init_boot manually."; fi;
fi;
'
fi

ADDON_HOOK=""
if [ -n "${TUNING_ZIP:-}" ] && [ -f "$TUNING_ZIP" ]; then
    cp "$TUNING_ZIP" "$Z/k618_tuning.zip"
    ADDON_HOOK='
### Bundled Kernel Add-on Module (v4.2, dual 6.18/7.3 support)
if [ -f "$AKHOME/k618_tuning.zip" ]; then
	if [ -x /data/adb/ksud ]; then
		ui_print " ";
		if is_zh; then ui_print "正在安装内置内核附加模块 (v4.2)..."; else ui_print "Installing bundled Kernel Add-on Module (v4.2)..."; fi;
		rm -rf /data/adb/modules/op16_hmbird_plugin 2>/dev/null;
		rm -f "$AKHOME/.ksu_rc";
		( /data/adb/ksud module install "$AKHOME/k618_tuning.zip" 2>&1; echo $? > "$AKHOME/.ksu_rc" ) | while IFS= read -r _line; do
			ui_print "${_line:- }";
		done;
		if [ "$(cat "$AKHOME/.ksu_rc" 2>/dev/null)" = "0" ]; then
			if is_zh; then ui_print "内核附加模块已通过 ksud 安装！"; else ui_print "Kernel Add-on Module installed via ksud!"; fi;
		else
			if is_zh; then ui_print "警告：ksud 模块安装返回非零状态"; else ui_print "Warning: ksud module install returned non-zero"; fi;
		fi;
		rm -f "$AKHOME/.ksu_rc";
	elif [ -d /data/adb/modules ]; then
		ui_print " ";
		if is_zh; then ui_print "正在解压内置内核附加模块 (v4.2)..."; else ui_print "Extracting bundled Kernel Add-on Module (v4.2)..."; fi;
		MODID=$(unzip -p "$AKHOME/k618_tuning.zip" module.prop 2>/dev/null | sed -n "s/^id=//p" | tr -d "\r\n");
		[ -n "$MODID" ] || MODID=k618_kernel_tuning;
		MODDIR="/data/adb/modules/$MODID";
		rm -rf "$MODDIR" && mkdir -p "$MODDIR";
		unzip -oq "$AKHOME/k618_tuning.zip" -x "META-INF/*" -d "$MODDIR";
		chmod 644 "$MODDIR/module.prop" "$MODDIR/sepolicy.rule" 2>/dev/null;
		chmod 755 "$MODDIR/"*.sh "$MODDIR/bin/"* 2>/dev/null;
		if is_zh; then ui_print "内核附加模块已解压到 $MODDIR！"; else ui_print "Kernel Add-on Module extracted to $MODDIR!"; fi;
	fi;
fi;
'
fi

cat > "$Z/anykernel.sh" <<EOF
### AnyKernel3 Ramdisk Mod Script
## osm0sis @ xda-developers

### AnyKernel setup
# global properties
properties() { '
kernel.string=OnePlus 13 GKI $REL ($LABEL)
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

soc=\$(getprop ro.soc.model 2>/dev/null);
[ -z "\$soc" ] || [ "\$soc" = SM8750 ] || abort "This kernel is for the OnePlus 13 (SM8750), not \$soc. Aborting...";

# Preserve stock boot AVB2 properties (os_version / security_patch / fingerprint) across OTA updates
if [ -x "\$AKHOME/tools/ak3_avb_footer" ] && [ -e "\$BLOCK" ]; then
	"\$AKHOME/tools/ak3_avb_footer" extract "\$BLOCK" "\$AKHOME/orig_avb.props" 2>/dev/null || true;
fi;

split_boot;
if [ -f "\$SPLITIMG/header" ]; then
	hdr_changed=0;
	hdr_has_cmdline=0;
	hdr_new="";
	while IFS= read -r hdr_line || [ -n "\$hdr_line" ]; do
		case "\$hdr_line" in
			cmdline=*)
				hdr_has_cmdline=1;
				set -f;
				for hdr_tok in \${hdr_line#cmdline=}; do
					if [ "\$hdr_tok" = "initcall_blacklist=qcom_geni_serial_init" ]; then
						hdr_changed=1;
					else
						hdr_new="\${hdr_new:+\$hdr_new }\$hdr_tok";
					fi;
				done;
				set +f;
				break;
				;;
		esac;
	done < "\$SPLITIMG/header";
	# Ensure all required OnePlus 13 7.3.11 boot cmdline parameters are present
	# (Image keeps stock GKI CONFIG_CMDLINE for 491/491 split-BTF alignment; stock/6.18 boot headers lack these!)
	req_cmdline="op13_modload_tolerate=1 driver_async_probe=synaptics_tcm_spi,synaptics_tcm_hbp oplus_bsp_synaptics_tcm2.async_probe=1 msm_drm.k618_bl_level=1433 printk.devkmsg=on log_buf_len=16M sysctl.kernel.panic_on_oops=0 panic=5 android_arch_task_struct_size=512 sched_proxy_exec=0 erofs.reserved_pages=64 restrict_cma_redirect=false sysctl.kernel.sched_util_clamp_min_rt_default=0 fw_devlink=on";
	set -f;
	for req_tok in \$req_cmdline; do
		req_key="\${req_tok%%=*}=";
		case " \$hdr_new " in
			*" \$req_key"*) ;;
			*) hdr_new="\${hdr_new:+\$hdr_new }\$req_tok"; hdr_changed=1 ;;
		esac;
	done;
	set +f;
	if [ "\$hdr_changed" = 1 ]; then
		if [ "\$hdr_has_cmdline" = 1 ]; then
			(while IFS= read -r hdr_line || [ -n "\$hdr_line" ]; do
				case "\$hdr_line" in
					cmdline=*) printf 'cmdline=%s\n' "\$hdr_new" || exit 1 ;;
					*) printf '%s\n' "\$hdr_line" || exit 1 ;;
				esac;
			done) < "\$SPLITIMG/header" > "\$SPLITIMG/header.tmp"
		else
			(cat "\$SPLITIMG/header"; printf 'cmdline=%s\n' "\$hdr_new") > "\$SPLITIMG/header.tmp"
		fi &&
			mv -f "\$SPLITIMG/header.tmp" "\$SPLITIMG/header" ||
			{ rm -f "\$SPLITIMG/header.tmp"; abort "Failed to update boot header. Aborting..."; };
		if is_zh; then ui_print "已写入 7.3.11 必需的 boot 启动参数 (op13_modload_tolerate / fw_devlink 等)"; else ui_print "Injected required 7.3.11 boot cmdline parameters (op13_modload_tolerate / fw_devlink / etc.)"; fi;
	fi;
fi;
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
${KSU_HOOK}
${ADDON_HOOK}
EOF

rm -f "$OUT"
(cd "$Z" && zip -r9 -q -X "$OUT" .)
echo "build_ak3_7311: OK -> $OUT ($(stat -c %s "$OUT") bytes, Linux $REL)"
