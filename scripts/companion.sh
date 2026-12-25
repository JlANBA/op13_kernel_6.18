#!/bin/bash
# Shared build and compatibility checks for the optional PJZ110 modules.
# Source after env.sh with the module name as the first argument.
module=${1:?expected a module name}
case "$module" in cvchg|uvctl) ;; *) echo "Unknown module: $module" >&2; exit 1 ;; esac
companion_out=$ROOT/out
if [[ ${OP13_POWER_TARGET:-exp3} == ksu2 ]]; then
    C=$ROOT/src/common-test4
    O=$ROOT/out/gki-7311-test4b
    REF=$ROOT/scripts
    companion_out=$ROOT/out/power-7311
    charger=$ROOT/out/boot-test4b/stage/rd-ksu2/lib/modules/oplus_chg_v2.ko
    export KBUILD_KCONFIG="$O/Kconfig.pjz110" RUSTUP_TOOLCHAIN=1.98.1 LIBCLANG_PATH=/usr/lib/llvm-22/lib
    export KBUILD_BUILD_TIMESTAMP="$(git -C "$ROOT/src/common" show -s --format=%cD stable-tip)"
    KMAKE=(make -C "$C" O="$O" ARCH=arm64 LLVM=1 LLVM_IAS=1 LOCALVERSION= KCPPFLAGS=-D__ANDROID_COMMON_KERNEL__)
    release=$(<"$O/include/config/kernel.release")
    [[ $release == 7.3.11-bushi.love-test4b ]] || { echo "Unexpected kernel: $release" >&2; exit 1; }
    cmp "$ROOT/out/boot-test4b/Module.symvers.ksu2.before" "$O/Module.symvers"
    grep -qx 'CONFIG_KSU=y' "$ROOT/out/boot-test4b/config-ksu2"
elif [[ ${OP13_POWER_TARGET:-exp3} == release ]]; then
    C=$ROOT/src/common-test4-mc
    O=$ROOT/out/gki-7311-release
    REF=$ROOT/scripts
    companion_out=$ROOT/out/power-7311-release
    charger=$ROOT/out/boot-release/stage/rd/lib/modules/oplus_chg_v2.ko
    export KBUILD_KCONFIG="$O/Kconfig.pjz110" RUSTUP_TOOLCHAIN=1.98.1 LIBCLANG_PATH=/usr/lib/llvm-22/lib
    export KBUILD_BUILD_TIMESTAMP="$(git -C "$ROOT/src/common" show -s --format=%cD stable-tip)"
    KMAKE=(make -C "$C" O="$O" ARCH=arm64 LLVM=1 LLVM_IAS=1 LOCALVERSION= KCPPFLAGS=-D__ANDROID_COMMON_KERNEL__)
    release=$(<"$O/include/config/kernel.release")
    [[ $release == 7.3.11-bushi.love ]] || { echo "Unexpected kernel: $release" >&2; exit 1; }
    cmp "$ROOT/out/boot-release/Module.symvers.before" "$O/Module.symvers"
    grep -qx 'CONFIG_KSU=y' "$ROOT/out/boot-release/config-release"
else
    [[ ${OP13_POWER_TARGET:-exp3} == exp3 ]] || exit 2
    release=$(<"$O/include/config/kernel.release")
    [[ $release =~ ^6\.18\.[0-9]+-bushi\.love(-exp3)?$ ]] || { echo "Unexpected kernel: $release" >&2; exit 1; }
    charger=$ROOT/out/boot/stage/rd/lib/modules/oplus_chg_v2.ko
fi
test -s "$charger" && test -s "$O/Module.symvers" || { echo 'Build boot-full.img first' >&2; exit 1; }
for config in KPROBES KALLSYMS MODULES MODVERSIONS; do
    grep -qx "CONFIG_$config=y" "$O/.config" || { echo "Missing CONFIG_$config" >&2; exit 1; }
done

cache=$companion_out/$module/downloads
mkdir -p "$cache"
work=$(mktemp -d "$companion_out/$module/build.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
download() {
    local dest=$cache/$1 sum=$2 url=$3
    if ! echo "$sum  $dest" | sha256sum --check --status 2>/dev/null; then
        curl -fsSL --max-time 90 --retry 3 "$url" -o "$work/$1"
        echo "$sum  $work/$1" | sha256sum --check
        mv "$work/$1" "$dest"
    fi
}

build_companion() {
    pkg=$work/module
    unzip -q "$cache/upstream.zip" -x 'bin/ko/*' -d "$pkg"
    cp "$cache/LICENSE" "$pkg/"
    cp "$cache/$module.c" "$work/"
    printf 'obj-m := %s.o\n' "$module" > "$work/Makefile"
    "${KMAKE[@]}" -j"$J" M="$work" modules >/dev/null
    ko=$pkg/bin/$module.ko
    llvm-strip --strip-debug "$work/$module.ko" -o "$ko"
    "$O/scripts/sign-file" sha256 "$O/certs/signing_key.pem" "$O/certs/signing_key.x509" "$ko"
    chmod 0644 "$ko"
    vm=$(modinfo -F vermagic "$ko")
    [[ ${vm%% *} == "$release" && $vm == "$(modinfo -F vermagic "$charger")" ]] || {
        echo "Wrong module vermagic: $vm" >&2; exit 1
    }
    python3 -I - "$REF" "$O/Module.symvers" "$ko" "$charger" <<'PY'
import sys
from pathlib import Path
sys.path.insert(0, sys.argv[1])
from k618_stage_crc import imports, sections

kernel = {}
for line in Path(sys.argv[2]).read_text().splitlines():
    crc, symbol, provider, *_ = line.split()
    if provider == "vmlinux":
        kernel[symbol] = int(crc, 16)
data = Path(sys.argv[3]).read_bytes()
table = sections(data)[0]
deps = imports(data, table)
if not {"module_layout", "register_kprobe", "unregister_kprobe"} <= deps.keys():
    sys.exit("Missing probe or module version information")
for symbol, crc in deps.items():
    if kernel.get(symbol) != crc:
        sys.exit("Missing or mismatched export: " + symbol)
driver = sections(Path(sys.argv[4]).read_bytes())[0]
key = ".gnu.linkonce.this_module"
if table[key][5] != driver[key][5]:
    sys.exit("struct module size differs from oplus_chg_v2")
print(f"{Path(sys.argv[3]).stem}: {len(deps)} imports match, struct module {table[key][5]:#x}")
PY
    llvm-nm --defined-only "$charger" | awk '$2 ~ /^[tT]$/ {print $3}' > "$work/symbols"
    for name in "$@"; do
        grep -Fxq "$name" "$work/symbols" || { echo "Missing charger function: $name" >&2; exit 1; }
    done
}

pack_companion() {
    local dest=$companion_out/$module/$module-$tag-$release.zip
    (cd "$pkg" && zip -q -r "$work/module.zip" .)
    unzip -tq "$work/module.zip"
    mv "$work/module.zip" "$dest"
    sha256sum "$dest"
}
