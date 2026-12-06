#!/bin/bash
# build_ksu_lkm.sh: build official KernelSU out-of-tree LKM (android17-6.18_kernelsu.ko) matched
# against this kernel's exact vmlinux and .config, with a 0-byte __versions section as required
# by ksuinit's runtime kallsyms relocation, verified with KernelSU's check_symbol.
set -e
. "$(dirname "$0")/env.sh"

KSU_DIR="$ROOT/src/KernelSU-LKM/kernel"
OUT_DIR="$ROOT/out/ksu-lkm"
[ -f "$KSU_DIR/Kbuild" ] || { echo "build_ksu_lkm: $KSU_DIR missing (run scripts/fetch.sh)"; exit 1; }
[ -f "$O/vmlinux" ] || { echo "build_ksu_lkm: build the kernel first (scripts/build_gki.sh)"; exit 1; }
mkdir -p "$OUT_DIR"

# Install UAPI headers so KernelSU's preinit runner builds
if [ ! -f "$O/usr/include/linux/unistd.h" ]; then
	"${KMAKE[@]}" headers_install INSTALL_HDR_PATH="$O/usr" > "$OUT_DIR/headers.log" 2>&1
fi

"${KMAKE[@]}" M="$KSU_DIR" CONFIG_KSU=m clean > /dev/null 2>&1 || true
# Pass 1: compile all objects and capture exact Kbuild modfinal command lines
"${KMAKE[@]}" M="$KSU_DIR" CONFIG_KSU=m KBUILD_MODPOST_WARN=1 -j"$J" modules > "$OUT_DIR/build.log" 2>&1

# Pass 2: regenerate kernelsu.mod.c against an empty Module.symvers so __versions has size 0
# (official KernelSU DDK behavior; ksuinit resolves symbols from /proc/kallsyms at boot)
cp -a "$O/Module.symvers" "$OUT_DIR/Module.symvers.bak"
trap 'mv -f "$OUT_DIR/Module.symvers.bak" "$O/Module.symvers"' EXIT
: > "$O/Module.symvers"
rm -f "$KSU_DIR/kernelsu.mod.c" "$KSU_DIR/kernelsu.mod.o" "$KSU_DIR/kernelsu.ko"
"${KMAKE[@]}" M="$KSU_DIR" CONFIG_KSU=m KBUILD_MODPOST_WARN=1 -j"$J" modules > "$OUT_DIR/modpost.log" 2>&1 || true
mv -f "$OUT_DIR/Module.symvers.bak" "$O/Module.symvers"
trap - EXIT

# Linux 6.18 extended modversions emits empty `= ;` for ____version_ext_names[] when symvers is empty
sed -i 's/^;$/{};/' "$KSU_DIR/kernelsu.mod.c"
(
	cd "$KSU_DIR"
	eval "$(sed -n 's/^savedcmd_kernelsu\.mod\.o := //p' .kernelsu.mod.o.cmd)"
	eval "$(sed -n 's/^savedcmd_kernelsu\.ko := //p' .kernelsu.ko.cmd)"
)

# Verify every symbol against our exact vmlinux and confirm __versions size == 0
clang "$KSU_DIR/tools/check_symbol.c" -o "$OUT_DIR/check_symbol"
"$OUT_DIR/check_symbol" "$KSU_DIR/kernelsu.ko" "$O/vmlinux"

# Strip debug info only (leave unsigned so ksuinit's in-memory ELF relocation succeeds)
llvm-strip --strip-debug -o "$OUT_DIR/android17-6.18_kernelsu.ko" "$KSU_DIR/kernelsu.ko"
echo "build_ksu_lkm: ok -> $OUT_DIR/android17-6.18_kernelsu.ko ($(du -h "$OUT_DIR/android17-6.18_kernelsu.ko" | cut -f1))"
