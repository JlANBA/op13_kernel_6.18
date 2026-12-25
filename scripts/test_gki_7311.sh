#!/bin/bash
# Local ACK core experiment only. No OP13 vendor drivers or boot packaging.
set -euo pipefail
cd "$(dirname "$0")/.."
root=$PWD
src=$root/src/common
variant=${VARIANT:-test1}
case "$variant" in
    test1) out=$root/out/gki-7311 ;;
    test2) out=$root/out/gki-7311-test2
           ;;
    *) exit 2 ;;
esac
export PATH=/usr/lib/llvm-22/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
export LC_ALL=C.UTF-8 RUSTUP_TOOLCHAIN=1.98.1 LIBCLANG_PATH=/usr/lib/llvm-22/lib
export KBUILD_BUILD_HOST=build-host KBUILD_BUILD_USER=build-user KBUILD_BUILD_VERSION=1
export KBUILD_BUILD_TIMESTAMP="$(git -C "$src" show -s --format=%cD stable-tip)"
jobs=${JOBS:-10}
mkdir -p "$out"
exec 8>"$out/.buildlock"
flock -n 8
if [[ $variant == test2 ]]; then
    export KBUILD_KCONFIG="$out/Kconfig.pjz110"
    { printf '%s\n' "$(<"$src/Kconfig")"; printf '%s\n' "$(<"$root/configs/Kconfig.7311-media")"; } > "$KBUILD_KCONFIG"
fi
mk=(make -C "$src" O="$out" ARCH=arm64 LLVM=1 LLVM_IAS=1 LOCALVERSION= KCPPFLAGS=-D__ANDROID_COMMON_KERNEL__)
date -Is
clang --version
rustc -vV
bindgen --version
pahole --version
"${mk[@]}" rustavailable
"${mk[@]}" gki_defconfig
"$src/scripts/config" --file "$out/.config" --set-str LOCALVERSION "-bushi.love-$variant" -d LOCALVERSION_AUTO
"${mk[@]}" olddefconfig
for key in ARM64 ARM64_4K_PAGES MODULES MODVERSIONS RUST ANDROID_BINDER_IPC_RUST ASHMEM_RUST; do
    grep -Fx "CONFIG_$key=y" "$out/.config" || { echo "Missing $key" >&2; exit 1; }
done
if [[ $variant == test2 ]]; then
    for key in DRM_CLIENT DRM_DISPLAY_HELPER DRM_DISPLAY_DP_HELPER; do
        grep -Fx "CONFIG_$key=y" "$out/.config"
    done
fi
"${mk[@]}" -j"$jobs" Image modules
grep -Fx "7.3.11-bushi.love-$variant" "$out/include/config/kernel.release"
test -s "$out/arch/arm64/boot/Image"
test -s "$out/Module.symvers"
stage=$(mktemp -d "$root/out/modules-7311.XXXXXX")
"${mk[@]}" -j"$jobs" INSTALL_MOD_PATH="$stage" INSTALL_MOD_STRIP=1 modules_install
echo "Installed modules: $stage"
date -Is
