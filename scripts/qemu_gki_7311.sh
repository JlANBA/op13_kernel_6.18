#!/bin/bash
# Test the actual Image in a QEMU virt guest, never touch a phone or disk.
set -euo pipefail
cd "$(dirname "$0")/.."
out=$PWD/out/gki-7311
work=$PWD/out/virt-7311
mkdir -p "$work"
busybox=${BUSYBOX_ARM64:?set BUSYBOX_ARM64 to the ARM64 static busybox}
qemu=${QEMU_ARM64:-qemu-system-aarch64}
mod=${BBR_KO:-$out/net/ipv4/tcp_bbr.ko}
test -s "$mod"
compile_guest() {
    clang-22 --target=aarch64-linux-gnu -fuse-ld=lld-22 -Os -static -fno-stack-protector \
        -nostdlib -nostdinc -Isrc/common/tools/include/nolibc -Iout/gki-7311/usr/include \
        -isystem "$(clang-22 -print-resource-dir)/include" "$1" -o "$2"
}
compile_guest tools/gki7311_binder.c "$out/binder-test"
extra=
if [[ -n ${SOC_STAGE:-} ]]; then
    compile_guest tools/soc7311_qrtr.c "$work/qrtr-test"
    read -ra selection <<< "${SOC_MODULES:?select module names without .ko}"
    extra=$(python3 -I scripts/virt_soc_7311.py "$SOC_STAGE" "$work" "${selection[@]}")
fi
"$out/usr/gen_init_cpio" - <<EOF | gzip -n > "$work/initrd.gz"
dir /dev 755 0 0
dir /dev/binderfs 755 0 0
nod /dev/console 600 0 0 c 5 1
nod /dev/null 666 0 0 c 1 3
nod /dev/ttyAMA0 600 0 0 c 204 64
dir /proc 555 0 0
dir /sys 555 0 0
dir /bin 755 0 0
file /bin/busybox $busybox 755 0 0
slink /bin/sh busybox 777 0 0
file /init $PWD/tools/gki7311_init.sh 755 0 0
file /bin/binder-test $out/binder-test 755 0 0
file /tcp_bbr.ko $mod 644 0 0
$extra
EOF
timeout 120 "$qemu" -machine virt,gic-version=3 -cpu max -smp 2 -m 1536 \
    -nodefaults -display none -serial stdio -monitor none -nic none -no-reboot \
    -kernel "$out/arch/arm64/boot/Image" -initrd "$work/initrd.gz" \
    -append 'console=ttyAMA0 earlycon=pl011,0x9000000 panic=1 rdinit=/init' </dev/null 2>&1 | tee "$work/serial.log"
if [[ -n ${SOC_STAGE:-} ]]; then
    awk '/^SOC loaded / {sub(/\r$/, "", $3); print $3}' "$work/serial.log" | cmp - "$work/soc.list"
    if grep -qx 'qrtr.ko' "$work/soc.list"; then
        grep -q '^QRTR datagram OK' "$work/serial.log"
    fi
fi
grep -F 'GKI7311: PASS' "$work/serial.log"
grep -F 'Power down' "$work/serial.log"
if grep -Eq 'Kernel panic|BUG: |Oops:|WARNING:|Unknown symbol|disagrees about version|BTF: .*Invalid|module verification failed|CFI failure' "$work/serial.log"; then exit 1; fi
