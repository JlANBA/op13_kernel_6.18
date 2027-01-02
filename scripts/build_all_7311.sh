#!/bin/bash
# Self-contained end-to-end packager for OnePlus 13 (SM8750 / PJZ110) Linux 7.3.11
# (BORE 7.1.0r2 + ADIOS + BBRv3 + NoMount v2.4.1 + M16 GPU UV + OP16 mods8975 techpacks + OP16 soc8975 WALT + HMBird II)
#
# Usage:
#   bash scripts/build_all_7311.sh [--skip-compile]
#
# Outputs under out/boot-release/:
#   - boot-full.img                                   (Clean AVB-signed 96 MiB boot image)
#   - boot-fasttest-ksu.img                           (fastboot boot test image with 7.3 /kernelsu.ko overlay)
#   - AnyKernel3-OP13-7.3.11-Clean.zip                (Clean AnyKernel3 flashable zip)
#   - AnyKernel3-OP13-7.3.11-KSU-LKM.zip              (AnyKernel3 zip with 7.3 /kernelsu.ko overlay)
#   - out/ksu-lkm/android18-7.3_kernelsu.ko           (Official KernelSU-LKM module)
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT=$PWD
REL=7.3.11-android18-0-geeb97cbfb69f-ab20261231-4k
C=$ROOT/src/common-test4-mc
O=$ROOT/out/gki-7311-release
GKI_STAGE=$ROOT/out/modules-7311-release
SOC_WORK=$ROOT/out/soc-7311-local
MEDIA_WORK=$ROOT/out/media-7311-local
VENDOR_WORK=$ROOT/out/vendor-7311-local
AUDCAM_WORK=$ROOT/out/audcam-7311-local
B=$ROOT/out/boot-release
T=$B/stage
ST=$ROOT/device/op13/stock
JOBS=${JOBS:-$(nproc)}
SKIP_COMPILE=0
[[ "${1:-}" == "--skip-compile" ]] && SKIP_COMPILE=1

source "$ROOT/scripts/toolchain_7311.sh"
export VARIANT=release
export OP13_WALT_8975=${OP13_WALT_8975:-1}
export KBUILD_KCONFIG="$O/Kconfig.pjz110"
export KBUILD_BUILD_HOST=build-host KBUILD_BUILD_USER=build-user KBUILD_BUILD_VERSION=1
export KBUILD_BUILD_TIMESTAMP="$(git -C "$ROOT/src/common" show -s --format=%cD stable-tip)"
KMAKE=(make -C "$C" O="$O" ARCH=arm64 LLVM=1 LLVM_IAS=1 LOCALVERSION= KCPPFLAGS=-D__ANDROID_COMMON_KERNEL__)
SIGN() { "$O/scripts/sign-file" sha256 "$O/certs/signing_key.pem" "$O/certs/signing_key.x509" "$1"; }

test "$(head -1 "$O/include/config/kernel.release")" = "$REL" || {
    echo "build_all_7311: unexpected kernel.release $(head -1 "$O/include/config/kernel.release")" >&2
    exit 1
}

if [[ "$SKIP_COMPILE" == 0 ]]; then
    echo "=== [1/4] Building OP16 Media, Vendor, Audcam ==="
    SOC_WORK="$SOC_WORK" MEDIA_SRC="$MEDIA_WORK/media" MEDIA_LOG="$MEDIA_WORK/logs" JOBS="$JOBS" \
        bash "$ROOT/scripts/build_media_7311.sh"
    SOC_WORK="$SOC_WORK" MEDIA_WORK="$MEDIA_WORK" VENDOR_SRC="$VENDOR_WORK/vendor" \
        VENDOR_OUT="$VENDOR_WORK" VENDOR_LOG="$VENDOR_WORK/logs" JOBS="$JOBS" \
        bash "$ROOT/scripts/build_vendor_7311.sh"
    SOC_WORK="$SOC_WORK" VENDOR_WORK="$VENDOR_WORK" AUDCAM_SRC="$AUDCAM_WORK/audcam" \
        AUDCAM_OUT="$AUDCAM_WORK" AUDCAM_LOG="$AUDCAM_WORK/logs" JOBS="$JOBS" \
        bash "$ROOT/scripts/build_audcam_7311.sh"
fi

echo "=== [2/4] Staging all modules + building OP16 WALT/Sched, HANS, helpers, KSU-LKM ==="
rm -rf "$B" && mkdir -p "$T/rd/lib/modules" "$T/mods/lib/modules/$REL/kernel" "$B/helpers" "$B/tango32"
K=$T/mods/lib/modules/$REL/kernel

# Collect stripped+signed external modules: SoC, Media (OP16), Vendor, Audcam
stage_ko() {
    local src_ko=$1 dst_ko="$K/$(basename "$1")"
    llvm-strip --strip-debug -o "$dst_ko" "$src_ko"
    SIGN "$dst_ko"
}

for ko in "$SOC_WORK/stage/lib/modules/$REL/updates/"*.ko; do
    cp "$ko" "$K/$(basename "$ko")"
done
while read -r ko; do
    [[ "$(basename "$ko")" == "ipclite_test.ko" ]] && continue
    stage_ko "$ko"
done < <(find "$MEDIA_WORK/media" -name '*.ko' | sort)
while read -r ko; do
    stage_ko "$ko"
done < <(find "$VENDOR_WORK/obj" -name '*.ko' | sort)
while read -r ko; do
    stage_ko "$ko"
done < <(find "$AUDCAM_WORK/obj" -name '*.ko' | sort)

# Build OP16 WALT + Sched (8 modules incl. HMBird II) directly into $K
JOBS="$JOBS" bash "$ROOT/scripts/build_sched_7311.sh" "$K" "$SOC_WORK" "$MEDIA_WORK" "$VENDOR_WORK" "$AUDCAM_WORK"

# Build HANS (1 module) directly into $K
JOBS="$JOBS" bash "$ROOT/scripts/build_hans_7311.sh" "$K" "$SOC_WORK" "$MEDIA_WORK" "$VENDOR_WORK" "$AUDCAM_WORK"

# Build k618_load.ko, tango32.ko, and static ARM64 /k618_umh
cp "$ROOT/modules/k618_load.c" "$B/helpers/"
echo "obj-m += k618_load.o" > "$B/helpers/Kbuild"
"${KMAKE[@]}" M="$B/helpers" modules > "$B/helpers/build.log" 2>&1
stage_ko "$B/helpers/k618_load.ko"

cp "$ROOT/modules/tango32/tango32.c" "$ROOT/modules/tango32/tango32.h" "$B/tango32/"
echo "obj-m += tango32.o" > "$B/tango32/Kbuild"
"${KMAKE[@]}" M="$B/tango32" modules > "$B/tango32/build.log" 2>&1
stage_ko "$B/tango32/tango32.ko"

clang --target=aarch64-linux-gnu -O2 -nostdlib -static -ffreestanding -fno-stack-protector \
    -fuse-ld=lld -Wl,--build-id=none -s -o "$T/rd/k618_umh" "$ROOT/modules/k618_umh.c"
chmod 755 "$T/rd/k618_umh"

# Build Official KernelSU-LKM against current 7.3.11 vmlinux (two-pass: empty __versions + unsigned, verified by check_symbol)
KSU_ROOT=$(realpath "$ROOT/src/KernelSU-LKM")
KSU_SRC="$KSU_ROOT/kernel"
KSU_WORK="$ROOT/out/ksu-lkm-7311"
KSU_OUT="$ROOT/out/ksu-lkm"
rm -rf "$KSU_WORK" && mkdir -p "$KSU_WORK" "$KSU_OUT"
cp -a "$KSU_SRC"/* "$KSU_WORK/"
ln -sfn "$KSU_ROOT/uapi" "$KSU_WORK/include/uapi"
# Pass 1: compile all objects and record link commands
"${KMAKE[@]}" M="$KSU_WORK" KSU_KERNEL_DIR="$KSU_WORK" KSU_LKM=1 CONFIG_KSU=m KBUILD_MODPOST_WARN=1 -j"$JOBS" modules > "$KSU_OUT/build.log" 2>&1
# Pass 2: rebuild kernelsu.mod.c against empty Module.symvers so __versions is empty (required by ksuinit)
cp -a "$O/Module.symvers" "$KSU_OUT/Module.symvers.bak"
restore_symvers() { [ -f "$KSU_OUT/Module.symvers.bak" ] && mv -f "$KSU_OUT/Module.symvers.bak" "$O/Module.symvers"; }
trap restore_symvers EXIT
: > "$O/Module.symvers"
rm -f "$KSU_WORK/kernelsu.mod.c" "$KSU_WORK/kernelsu.mod.o" "$KSU_WORK/kernelsu.ko"
"${KMAKE[@]}" M="$KSU_WORK" KSU_KERNEL_DIR="$KSU_WORK" KSU_LKM=1 CONFIG_KSU=m KBUILD_MODPOST_WARN=1 -j"$JOBS" modules > "$KSU_OUT/modpost.log" 2>&1 || true
restore_symvers
trap - EXIT
[ -f "$KSU_WORK/kernelsu.mod.c" ] || { tail -20 "$KSU_OUT/modpost.log" >&2; exit 1; }
sed -i 's/^;$/{};/' "$KSU_WORK/kernelsu.mod.c"
(
    cd "$KSU_WORK"
    eval "$(sed -n 's/^savedcmd_kernelsu\.mod\.o := //p' .kernelsu.mod.o.cmd)"
    eval "$(sed -n 's/^savedcmd_kernelsu\.ko := //p' .kernelsu.ko.cmd)"
)
clang "$KSU_WORK/tools/check_symbol.c" -o "$KSU_OUT/check_symbol"
"$KSU_OUT/check_symbol" "$KSU_WORK/kernelsu.ko" "$O/vmlinux"
# Strip debug info and keep UNSIGNED so ksuinit's in-memory ELF relocation works
llvm-strip --strip-debug -o "$KSU_OUT/android18-7.3_kernelsu.ko" "$KSU_WORK/kernelsu.ko"
echo "KSU-LKM built & check_symbol OK: $KSU_OUT/android18-7.3_kernelsu.ko ($(stat -c %s "$KSU_OUT/android18-7.3_kernelsu.ko") bytes)"

# Drop non-OP13, safety-excluded, and unusable modules (aligned with upstream build_release_7311.sh)
DROP="governor_msm_adreno_tz governor_gpubw_mon oplus_bsp_memleak_detect qcom-dload-mode qcom_dynamic_ramoops qcom_wdt_core gh_virt_wdt f_fs_ipc_log ptp_kvm ipclite_test"
mods_drop=$(sed -e 's/#.*//' -e '/^[[:space:]]*$/d' "$ROOT/device/op13/mods-drop.txt")
for d in $mods_drop $DROP; do
    rm -f "$K/$d.ko" "$K/${d//-/_}.ko" "$K/${d//_/-}.ko"
done

# Verify boot-critical modules
for m in smcinvoke_dlkm qseecom_dlkm si_core_module mem_object msm_drm msm_kgsl \
         synx-impl ipclite synx-driver msm_hw_fence sched-walt oplus_bsp_sched_ext \
         qcom_ice ufshcd-crypto-qti oplus_mdmfeature dwc3-msm usb_f_gsi tango32; do
    [ -f "$K/$m.ko" ] || { echo "build_all_7311: MISSING critical module $m.ko" >&2; exit 1; }
done

# Stage GKI modules (no collision with external/drop)
canon() { basename "$1" .ko | tr '-' '_'; }
declare -A HAVE DROP_SET
for f in "$K"/*.ko; do HAVE[$(canon "$f")]=1; done
for d in $mods_drop $DROP; do DROP_SET[${d//-/_}]=1; done
while read -r f; do
    c=$(canon "$f")
    [ -n "${HAVE[$c]:-}" ] && continue
    [ -n "${DROP_SET[$c]:-}" ] && continue
    cp "$f" "$K/"
    HAVE[$c]=1
done < <(find "$GKI_STAGE/lib/modules/$REL/kernel" -name '*.ko' | sort)

echo "=== [3/4] depmod + mklists + strict 100% CRC check ==="
cp "$O/modules.builtin" "$O/modules.builtin.modinfo" "$T/mods/lib/modules/$REL/"
depmod -b "$T/mods" -F "$O/System.map" -e "$REL" 2> "$B/depmod.err" || {
    head -40 "$B/depmod.err" >&2
    exit 1
}
M=$T/mods/lib/modules/$REL
cp "$K"/*.ko "$T/rd/lib/modules/"
sed -e 's|kernel/|/lib/modules/|g' "$M/modules.dep" > "$T/rd/lib/modules/modules.dep"
cp "$M/modules.alias" "$M/modules.softdep" "$M/modules.builtin" "$M/modules.builtin.modinfo" "$T/rd/lib/modules/"

# Match upstream build_release_7311.sh: defer vendor scheduler initialization
# ahead of HMBird and HANS, followed by peripheral/charging OnePlus extras.
cat > "$B/late-extras.list" <<'EOF'
sched-walt
sched-penalty
cpufreq_bouncing
oplus_bsp_sched_assist
oplus_bsp_frame_boost
oplus_bsp_task_overload
oplus_bsp_close_loop
oplus_bsp_sched_ext
oplus_sys_hans
kernel_fb
oplus_mm_kevent
oplus_mm_kevent_fb
oplus_magcvr_notify
oplus_magnetic_cover
oplus_magcvr_ak09973
oplus_magcvr_mkh100a
oplus_magcvr_mxm1120
oplus_bsp_tri_key
oplus_ak09970
oplus_secure_common
oplus_bsp_uff_fp_driver
haptic_feedback
oplus_haptic
oplus_sensor_deviceinfo
oplus_sensor_feedback
oplus_sensor_interact
oplus_sensor_ir_core
oplus_sensor_kookong_ir_spi
oplus_nfc
nxp-nci
stm_nfc_i2c
stm_st54se_gpio
oplus_power_hook
oplus_rpmh_statics
oplus_standby_netlink
oplus_subsys_sleep_monitor
oplus_mdmrst
oplus_sync_fence
oplus_cfg
ufcs_class
test_kit
oplus_chg_v2
oplus_gauge_i2c_rst
oplus_wireless_pen
EOF

mkdir -p "$B/full"
python3 -I "$ROOT/scripts/mklists.py" "$T/rd/lib/modules" "$ST" "$B/full" "$B/late-extras.list"
python3 -I "$ROOT/scripts/hold_trace_7311.py" "$T/rd/lib/modules" "$B/full"
python3 -I "$ROOT/scripts/check_op13_load_7311.py" "$T/rd/lib/modules"
python3 -I - "$T/rd/lib/modules" <<'PY'
from pathlib import Path
import sys
rd = Path(sys.argv[1])
order = [l.strip() for l in (rd / "modules.load").read_text().splitlines() if l.strip()]
order += [l.strip() for l in (rd / "k618_batch.load").read_text().splitlines() if l.strip()]
pos = {name: idx for idx, name in enumerate(order)}
for need in ("msm_hw_fence.ko", "synx-driver.ko", "msm_drm.ko", "msm_kgsl.ko"):
    if need not in pos:
        raise SystemExit(f"boot load order check failed: missing {need}")
if not (pos["msm_hw_fence.ko"] < pos["synx-driver.ko"] < pos["msm_drm.ko"] and pos["synx-driver.ko"] < pos["msm_kgsl.ko"]):
    raise SystemExit(f"boot load order mismatch: { {k: pos[k] for k in ('msm_hw_fence.ko','synx-driver.ko','msm_drm.ko','msm_kgsl.ko')} }")
print(f"boot load order OK: msm_hw_fence({pos['msm_hw_fence.ko']}) < synx-driver({pos['synx-driver.ko']}) < msm_drm({pos['msm_drm.ko']}), msm_kgsl({pos['msm_kgsl.ko']})")
PY
python3 -I "$ROOT/scripts/k618_stage_crc.py" --strict "$O/Module.symvers" "$T/rd/lib/modules" > "$B/crc.txt"
tail -10 "$B/crc.txt"

echo "=== [4/4] Packing Clean & KSU-LKM dual-track boot images + AnyKernel3 zips ==="
GKI_CMDLINE=$(sed -n 's/^CONFIG_CMDLINE="\(.*\)"$/\1/p' "$C/arch/arm64/configs/gki_defconfig")
REL_CMDLINE="op13_modload_tolerate=1 driver_async_probe=synaptics_tcm_spi,synaptics_tcm_hbp oplus_bsp_synaptics_tcm2.async_probe=1 msm_drm.k618_bl_level=1433 printk.devkmsg=on log_buf_len=16M sysctl.kernel.panic_on_oops=0 panic=5 android_arch_task_struct_size=512 sched_proxy_exec=0 erofs.reserved_pages=64 restrict_cma_redirect=false sysctl.kernel.sched_util_clamp_min_rt_default=0 fw_devlink=on"
profile=$(realpath "$ROOT/perf/kernel.afdo")
BOOT_PART=$((96 * 1024 * 1024))
AVB=$ROOT/tools/avb
avb_prop() { sed -n "s/^$1=//p" "$ST/avb-boot.txt"; }
AVB_OSV=$(avb_prop os_version); AVB_SPL=$(avb_prop security_patch); AVB_FP=$(avb_prop fingerprint)

restore_cfg() {
    "$C/scripts/config" --file "$O/.config" --set-str INITRAMFS_SOURCE "" --set-str CMDLINE "$GKI_CMDLINE"
    "${KMAKE[@]}" olddefconfig > /dev/null 2>&1 || true
}
trap restore_cfg EXIT

btf_sha() {
    local tmp="$B/.btf.sha.tmp"
    llvm-objcopy --dump-section .BTF="$tmp" "$1" /dev/null
    sha256sum "$tmp" | cut -d' ' -f1
    rm -f "$tmp"
}
EXPECTED_BTF=$(btf_sha "$O/vmlinux")

build_embedded_image() {
    local rd_dir=$1 out_img=$2 cmdline_extra=$3
    local cpio="$B/initramfs.cpio"
    (cd "$rd_dir" && find . -mindepth 1 | sed 's|^\./||' | LC_ALL=C sort | cpio -o -H newc -R 0:0 --quiet) > "$cpio"
    cp "$O/Module.symvers" "$B/Module.symvers.before"
    "$C/scripts/config" --file "$O/.config" \
        --set-str INITRAMFS_SOURCE "$cpio" \
        -d INITRAMFS_FORCE \
        -e RD_ZSTD -e INITRAMFS_COMPRESSION_ZSTD \
        --set-str CMDLINE "$GKI_CMDLINE"
    "${KMAKE[@]}" olddefconfig > /dev/null
    cp "$O/.config" "$B/config-release"
    "${KMAKE[@]}" CLANG_AUTOFDO_PROFILE="$profile" -j"$JOBS" Image > "$B/relink.log" 2>&1
    local got_btf
    got_btf=$(btf_sha "$O/vmlinux")
    if [ "$got_btf" != "$EXPECTED_BTF" ]; then
        echo "build_all_7311: vmlinux .BTF changed during embedded relink ($EXPECTED_BTF -> $got_btf); modules would mismatch" >&2
        exit 1
    fi
    python3 -I - "$O/arch/arm64/boot/Image" "$B/config-release" <<'PY'
from pathlib import Path
import sys, zlib
image = Path(sys.argv[1]).read_bytes()
if zlib.decompress(image[image.index(b"IKCFG_ST") + 8:], 31) != Path(sys.argv[2]).read_bytes():
    raise SystemExit("final Image config differs from config-release")
PY
    cmp -s <(awk -F'\t' '$3 == "vmlinux"' "$B/Module.symvers.before" | sort) <(sort "$O/vmlinux.symvers") || {
        echo "build_all_7311: vmlinux.symvers changed during relink!" >&2
        exit 1
    }
    cp "$O/arch/arm64/boot/Image" "$out_img"
}

sign_avb_boot() {
    local img=$1
    python3 -I "$AVB/avbtool.py" add_hash_footer --image "$img" --partition_size "$BOOT_PART" \
        --partition_name boot --algorithm SHA256_RSA4096 --key "$AVB/testkey_rsa4096.pem" \
        --prop "com.android.build.boot.os_version:$AVB_OSV" \
        --prop "com.android.build.boot.fingerprint:$AVB_FP" \
        --prop "com.android.build.boot.security_patch:$AVB_SPL"
}

# Clean embedded Image + AVB-signed boot-full.img + AnyKernel3 Clean zip
build_embedded_image "$T/rd" "$B/Image-clean" "$REL_CMDLINE"
python3 "$ROOT/src/mkbootimg/mkbootimg.py" --header_version 4 --kernel "$B/Image-clean" --cmdline "$REL_CMDLINE" -o "$B/boot-full.img"
sign_avb_boot "$B/boot-full.img"
VARIANT=release KSU_LKM_KO="" TUNING_ZIP="" bash "$ROOT/scripts/build_ak3_7311.sh"
mv -f "$B/AnyKernel3-OP13-$REL.zip" "$B/AnyKernel3-OP13-7.3.11-Clean.zip"
[ -x "$ROOT/scripts/test_ak3.sh" ] && bash "$ROOT/scripts/test_ak3.sh" "$B/AnyKernel3-OP13-7.3.11-Clean.zip" || true

# KSU-LKM embedded Image (overlays 7.3 /kernelsu.ko in initramfs_last) + fastboot test image + AnyKernel3 KSU-LKM zips
rm -rf "$T/rd-ksu" && mkdir -p "$T/rd-ksu"
cp -a "$T/rd"/. "$T/rd-ksu/"
cp "$KSU_OUT/android18-7.3_kernelsu.ko" "$T/rd-ksu/kernelsu.ko"
chmod 0644 "$T/rd-ksu/kernelsu.ko"
build_embedded_image "$T/rd-ksu" "$B/Image-ksu" "$REL_CMDLINE"

python3 "$ROOT/src/mkbootimg/mkbootimg.py" --header_version 4 --kernel "$B/Image-ksu" --cmdline "$REL_CMDLINE" -o "$B/boot-fasttest-ksu.img"
cp -f "$B/boot-fasttest-ksu.img" "$B/boot-ksu-full.img"
sign_avb_boot "$B/boot-ksu-full.img"
cp -f "$B/boot-full.img" "$B/boot-clean-full.img"
cp -f "$B/boot-ksu-full.img" "$B/boot-full.img"
OPEN_ADDON="${OPEN_ADDON:-}"
PERSONAL_ADDON="${PERSONAL_ADDON:-}"
VARIANT=release KSU_LKM_KO="$KSU_OUT/android18-7.3_kernelsu.ko" TUNING_ZIP="$( [ -n "$OPEN_ADDON" ] && [ -f "$OPEN_ADDON" ] && echo "$OPEN_ADDON" || true )" bash "$ROOT/scripts/build_ak3_7311.sh"
mv -f "$B/AnyKernel3-OP13-$REL.zip" "$B/AnyKernel3-OP13-7.3.11-KSU-LKM.zip"
[ -x "$ROOT/scripts/test_ak3.sh" ] && bash "$ROOT/scripts/test_ak3.sh" "$B/AnyKernel3-OP13-7.3.11-KSU-LKM.zip" || true
if [ -n "$PERSONAL_ADDON" ] && [ -f "$PERSONAL_ADDON" ]; then
    VARIANT=release KSU_LKM_KO="$KSU_OUT/android18-7.3_kernelsu.ko" TUNING_ZIP="$PERSONAL_ADDON" bash "$ROOT/scripts/build_ak3_7311.sh"
    mv -f "$B/AnyKernel3-OP13-$REL.zip" "$B/AnyKernel3-OP13-7.3.11-Personal-KSU-LKM.zip"
fi
mv -f "$B/boot-clean-full.img" "$B/boot-full.img"

restore_cfg
trap - EXIT

echo "=== ALL DONE ==="
ls -lh "$B/boot-full.img" "$B/boot-fasttest-ksu.img" "$B/AnyKernel3-OP13-7.3.11-Clean.zip" "$B/AnyKernel3-OP13-7.3.11-KSU-LKM.zip" "$KSU_OUT/android18-7.3_kernelsu.ko"
