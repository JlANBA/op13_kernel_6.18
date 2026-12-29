#!/usr/bin/env python3
"""Full/Thin LTO link flags + AutoFDO link-time profile gate for vmlinux (skips KBUILD_EXTMOD).
Ported from walunt236/op13_kernel_6.18 (de04e48 + 8df7207). Idempotent."""
import os
import sys

C = os.path.abspath(sys.argv[1])
changed = []


def edit(rel, old, new, done=None):
    p = os.path.join(C, rel)
    with open(p, encoding="utf-8", errors="surrogateescape", newline="") as f:
        t = f.read()
    if (done or new) in t:
        return
    if t.count(old) != 1:
        sys.exit(f"full_lto: {rel}: anchor found {t.count(old)} times: {old[:70]!r}")
    with open(p, "w", encoding="utf-8", errors="surrogateescape", newline="") as f:
        f.write(t.replace(old, new, 1))
    if rel not in changed:
        changed.append(rel)


_LTO_TAIL = (
    "-mllvm -enable-ext-tsp-block-placement=1 "
    "-mllvm -enable-misched=true -mllvm -misched-postra=true -mllvm -enable-aarch64-lsr-cost-opt "
    "-mllvm -enable-aarch64-or-like-select -mllvm -enable-loop-distribute -mllvm -vectorizer-min-trip-count=2 "
    "-mllvm -enable-global-merge=false -mllvm -aarch64-enable-global-merge=false\n"
)
_PART_NEW1 = "KBUILD_LDFLAGS += $(if $(KBUILD_EXTMOD),,--lto-O3 --lto-CGO3 --lto-partitions=$(or $(OP13_LTO_PARTITIONS),1)) "

edit("init/Kconfig",
     "depends on !DEBUG_INFO_BTF || (PAHOLE_HAS_LANG_EXCLUDE && !LTO)",
     "depends on !DEBUG_INFO_BTF || PAHOLE_HAS_LANG_EXCLUDE")

edit("Makefile",
     "# Limit inlining across translation units to reduce binary size\n"
     "KBUILD_LDFLAGS += -mllvm -import-instr-limit=5\n",
     "# op13 fork: LTO link flags (tools/full_lto.py)\n"
     "ifdef CONFIG_LTO_CLANG_THIN\n"
     "KBUILD_LDFLAGS += --thinlto-cache-dir=$(objtree)/.thinlto-cache --thinlto-cache-policy=cache_size_bytes=8g "
     "$(if $(OP13_LTO_JOBS),--thinlto-jobs=$(OP13_LTO_JOBS)) $(if $(KBUILD_EXTMOD),,--lto-CGO3) "
     "-mllvm -import-instr-limit=60 -mllvm -partial-unrolling-threshold=16 "
     + _LTO_TAIL + "else\n" + _PART_NEW1
     + "-mllvm -partial-unrolling-threshold=16 -mllvm -enable-load-pre -mllvm -enable-constraint-elimination "
     + _LTO_TAIL + "endif\n",
     done="# op13 fork: LTO link flags")

edit("kernel/Makefile",
     "obj-$(CONFIG_IKCONFIG) += configs.o\n",
     "obj-$(CONFIG_IKCONFIG) += configs.o\nCFLAGS_REMOVE_configs.o += $(CC_FLAGS_LTO)\t# op13 fork LTO\n",
     done="CFLAGS_REMOVE_configs.o += $(CC_FLAGS_LTO)")

# scripts/Makefile.autofdo: gate --lto-sample-profile on CONFIG_LTO_CLANG so Full LTO keeps
# link-time AutoFDO profile, while keeping -plugin-opt=thinlto strictly in CONFIG_LTO_CLANG_THIN.
edit("scripts/Makefile.autofdo",
     "ifdef CONFIG_LTO_CLANG_THIN\n  ifdef CLANG_AUTOFDO_PROFILE\n",
     "# op13 fork: gate on CONFIG_LTO_CLANG so Full LTO keeps --lto-sample-profile (tools/full_lto.py)\n"
     "ifdef CONFIG_LTO_CLANG\n  ifdef CLANG_AUTOFDO_PROFILE\n",
     done="# op13 fork: gate on CONFIG_LTO_CLANG")

_AFDO_LD = "  KBUILD_LDFLAGS += --mllvm=-enable-fs-discriminator=true --mllvm=-improved-fs-discriminator=true"
edit("scripts/Makefile.autofdo",
     _AFDO_LD + " -plugin-opt=thinlto\n",
     _AFDO_LD + "\n  ifdef CONFIG_LTO_CLANG_THIN\n    KBUILD_LDFLAGS += -plugin-opt=thinlto\n  endif\n",
     done="    KBUILD_LDFLAGS += -plugin-opt=thinlto\n")

print(f"full_lto: {len(changed)} changes" + (f" ({', '.join(changed)})" if changed else ""))
