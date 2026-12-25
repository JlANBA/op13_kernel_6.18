#!/bin/bash
# Local disposable virt guest for test3b (405 external modules). No disk, phone, flashing or network.
set -euo pipefail
cd "$(dirname "$0")/.."
base=$(realpath ..)
work=$(realpath "${1:?supply test3b audcam work directory}")
export VARIANT=${VARIANT:-test2}
export MEDIA_SRC=$(realpath "$work/media") SOC_STAGE=$work/stage
export SOC_MODULES=${2:-virt}
release=7.3.11-bushi.love-$VARIANT
export BBR_KO=$SOC_STAGE/lib/modules/$release/kernel/net/ipv4/tcp_bbr.ko
export BUSYBOX_ARM64=${BUSYBOX_ARM64:-$base/qemu/busybox}
if [[ -z ${QEMU_ARM64:-} && -x $base/qemu/sysroot/usr/bin/qemu-system-aarch64 ]]; then
    export LD_LIBRARY_PATH=$base/qemu/sysroot/usr/lib/x86_64-linux-gnu
    export QEMU_ARM64=$base/qemu/sysroot/usr/bin/qemu-system-aarch64
fi
test -s "$work/verified.tsv"
test -s "$work/audcam.list"
test -f "$MEDIA_SRC/vendor/qcom/opensource/graphics-kernel/kgsl_timeline_wait.h"
bash scripts/qemu_gki_7311.sh
