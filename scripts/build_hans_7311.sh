#!/bin/bash
# OP13 release only. All HANS imports come from the patched GKI.
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT=$PWD
C=$ROOT/src/common-test4-mc
O=$ROOT/out/gki-7311-release
REL=7.3.11-android18-0-geeb97cbfb69f-ab20261231-4k
NAME=oplus_sys_hans

fail_hans() {
    echo "build_hans_7311: $*" >&2
    exit 1
}

[[ $# == 5 ]] || fail_hans 'usage: build_hans_7311.sh K SOC_WORK MEDIA_WORK VENDOR_WORK AUDCAM_WORK'
for dir in "$@"; do
    [[ -d "$dir" ]] || fail_hans "missing stage $dir"
done
K=$(realpath "$1")
[[ ! -e "$K/$NAME.ko" && ! -e "$K/${NAME//_/-}.ko" ]] || fail_hans "duplicate $NAME"
[[ -s "$C/include/linux/op13_hans.h" && -s "$C/drivers/android/binder/op13_hans.c" ]] ||
    fail_hans 'apply ack-7311-op13-hans.patch after the r3 Rust Binder patch'
[[ -s "$O/vmlinux" && -s "$O/Module.symvers" && -s "$O/Kconfig.pjz110" ]] ||
    fail_hans "incomplete GKI output $O"
[[ $(<"$O/include/config/kernel.release") == "$REL" ]] || fail_hans 'unexpected GKI release'
[[ -x "$O/scripts/sign-file" && -s "$O/certs/signing_key.pem" && -s "$O/certs/signing_key.x509" ]] ||
    fail_hans 'missing GKI signing tool or key pair'

for option in ARM64 RUST ANDROID_BINDER_IPC_RUST ANDROID_VENDOR_HOOKS TRACEPOINTS \
              CGROUPS CGROUP_FREEZER CFS_BANDWIDTH NET INET IPV6 NETFILTER \
              MODULES MODULE_SIG MODULE_SIG_SHA256 MODVERSIONS; do
    grep -qx "CONFIG_$option=y" "$O/.config" || fail_hans "need CONFIG_$option=y"
done
for symbol in op13_hans_register op13_hans_unregister __tracepoint_android_vh_do_send_sig_info \
              nf_register_net_hooks nf_unregister_net_hooks genl_register_family genl_unregister_family; do
    grep -Fq $'\t'"$symbol"$'\tvmlinux\t' "$O/Module.symvers" || fail_hans "missing GKI export $symbol"
done

export KBUILD_KCONFIG="$O/Kconfig.pjz110"
unset KBUILD_MODPOST_WARN KBUILD_MODPOST_NOFINAL KBUILD_EXTRA_SYMBOLS
W=$(mktemp -d "$ROOT/out/hans-7311.XXXXXX")
echo "HANS work: $W"
mkdir "$W/src" "$W/signed"
cp "$ROOT/modules/hans/"{Kbuild,hans.h,hans.c,hans_help.c,hans_netfilter.c} "$W/src/"
make -C "$C" O="$O" M="$W/src" ARCH=arm64 LLVM=1 LLVM_IAS=1 LOCALVERSION= \
    KCPPFLAGS=-D__ANDROID_COMMON_KERNEL__ -j"${JOBS:-12}" modules 2>&1 | tee "$W/build.log"

ko=$W/signed/$NAME.ko
llvm-strip --strip-debug -o "$ko" "$W/src/$NAME.ko"
"$O/scripts/sign-file" sha256 "$O/certs/signing_key.pem" "$O/certs/signing_key.x509" "$ko"
[[ $(modinfo -F name "$ko") == "$NAME" ]] || fail_hans 'wrong module name'
[[ $(modinfo -F vermagic "$ko") == "$REL "* ]] || fail_hans 'wrong vermagic'
[[ -n $(modinfo -F signer "$ko") && $(modinfo -F sig_hashalgo "$ko") == sha256 ]] ||
    fail_hans 'missing signature or unexpected hash'
deps=$(modinfo -F depends "$ko")
[[ -z "$deps" ]] || fail_hans "unexpected external dependencies: $deps"

# Validate all versioned imports, including module_layout and missing providers.
# The release script repeats the tree-wide CRC check after staging.
python3 -I - "$ROOT/scripts/k618_stage_crc.py" "$O/Module.symvers" "$ko" <<'PY'
import runpy
import sys
from pathlib import Path

crc = runpy.run_path(sys.argv[1])
providers = {}
for line in Path(sys.argv[2]).read_text().splitlines():
    value, symbol, owner, *_ = line.split()
    if owner == "vmlinux":
        providers[symbol] = int(value, 16)
data = Path(sys.argv[3]).read_bytes()
sections, _ = crc["sections"](data)
imports = crc["imports"](data, sections)
required = {"op13_hans_register", "op13_hans_unregister", "__tracepoint_android_vh_do_send_sig_info",
            "module_layout", "genl_register_family", "nf_register_net_hooks"}
missing = sorted(required - imports.keys())
bad = sorted(sym for sym, value in imports.items() if providers.get(sym) != value)
if missing or bad:
    raise SystemExit(f"HANS CRC verification failed, missing={missing}, invalid={bad}")
print(f"HANS: {len(imports)} versioned GKI imports verified")
PY
cp "$ko" "$K/"
echo "HANS: staged $NAME.ko ($REL)"
