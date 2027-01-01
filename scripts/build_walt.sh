#!/bin/bash
# build_walt.sh: WALT -- Qualcomm's window-assisted load tracking scheduler and its "walt" cpufreq
# governor (sched-walt), with OnePlus' yield penalty (sched-penalty) -- the two modules the stock
# phone loads first in its first stage.
#
# sched-walt: the SM8850 SoC repo's WALT (6.12; it knows sun: walt_config.c's "SUN"), with OnePlus'
# options (its registry entry in kernel/sched/walt/modules.bzl). It calls into OnePlus' scheduler
# modules (sched_assist, frame_boost, task_overload, cpufreq_bouncing), built by build_vendor.sh, so
# it is built after them, out of the SoC tree; the SoC modules themselves stay built without
# CONFIG_SCHED_WALT (configs/op13_overrides.bzl), against walt.h's stubs, as before.
# sched-penalty: the OnePlus 13's own (its 6.6 vendor kernel's penalty.c), against WALT's headers.
# oplus_bsp_close_loop: OnePlus' CPU close loop, the OnePlus 13's (a Makefile-only module), against
# WALT's headers and the close-loop callbacks walt_fix.py brings over from the OnePlus 13's own WALT.
#
# Run by build_vendor.sh, once OnePlus' modules it needs are built: OnePlus' modules and SoC modules
# still to be tried there link against it (schedinfo: walt_rq; hung_task_enh, cpu_mpam: WALT's task
# data).
#
# Modules in out/waltmods, their names in out/waltmods.list: build_bootimg.sh treats them as drivers
# new to the boot (boot.img holds them, boot-full.img loads them at the end of the batch). Logs in
# out/walt-log. A module that does not build is left out (the image is made without it).
set -e
. "$(dirname "$0")/env.sh"
W=$ROOT/out/walt
OUTM=$ROOT/out/waltmods
LOG=$ROOT/out/walt-log
[ -f "$S/Module.symvers" ] || { echo "build_walt: build the SoC modules first"; exit 1; }
rm -rf "$W" "$OUTM" "$LOG" && mkdir -p "$W/inc/linux" "$OUTM" "$LOG"
: > "$ROOT/out/waltmods.list"
WALT_SRC=$S/kernel/sched/walt
WALT_IS_8975=0
if [ "${OP13_WALT_8975:-1}" = 1 ] && [ -d "$ROOT/src/soc8975/kernel/sched/walt" ]; then
	WALT_SRC=$ROOT/src/soc8975/kernel/sched/walt
	WALT_IS_8975=1
	echo "build_walt: using OnePlus 16 (SM8975) native Linux 6.18 WALT"
	mkdir -p "$W/inc/linux/sched"
	[ -f "$ROOT/src/soc8975/include/linux/sched/walt.h" ] && ln -sfn "$ROOT/src/soc8975/include/linux/sched/walt.h" "$W/inc/linux/sched/walt.h"
fi
cp -r "$WALT_SRC" "$W/walt"
if [ "$WALT_IS_8975" = 1 ]; then
	python3 -I "$ROOT/scripts/walt_fix.py" --soc8975 "$W/walt"
else
	python3 -I "$ROOT/scripts/vendor_fix618.py" "$W/walt"
	python3 -I "$ROOT/scripts/walt_fix.py" "$W/walt"
fi
# its trace header names its directory from the kernel's include/trace (../../kernel/sched/walt): here
sed -i -E "s#(define[[:space:]]+TRACE_INCLUDE_PATH[[:space:]]+)\.[^[:space:]]*#\1$W/walt#" "$W"/walt/*.h
CONF=$W/soc-autoconf.h
soc_autoconf "$CONF"
OMRG=$(find "$ROOT/out/vendor" -path '*cpu/oplus_omrg/oplus_omrg.h' 2>/dev/null | head -1)
[ -n "$OMRG" ] && ln -sfn "$OMRG" "$W/inc/linux/oplus_omrg.h"
SYMS="$S/Module.symvers $(find "$ROOT/out/vendor" "$ROOT/out/oplus" "$ROOT/out/extra" -name Module.symvers 2>/dev/null | tr '\n' ' ') $(ls "$ROOT"/out/tp-log/*.symvers 2>/dev/null | tr '\n' ' ')"
# OnePlus' options for WALT (modules.bzl's copts) and its headers by OnePlus' paths
# (and the CPU close loop's callbacks: the OnePlus 13's WALT has them, its oplus_bsp_close_loop uses them)
COPTS="-DCONFIG_OPLUS_ADD_CORE_CTRL_MASK -DCONFIG_OPLUS_FEATURE_SCHED_ASSIST -DCONFIG_OPLUS_SCHED_HALT_MASK_PRT -DCONFIG_OPLUS_FEATURE_FRAME_BOOST -DCONFIG_OPLUS_FEATURE_SCHED_EXT -DCONFIG_OPLUS_FEATURE_GEAS -DCONFIG_OPLUS_FEATURE_CPU_CLOSE_LOOP"
[ "$WALT_IS_8975" = 1 ] && COPTS="$COPTS -DCONFIG_SCHED_WALT_NR_CPUS=8"
# OnePlus' scheduler headers (sa_fair.h, frame_group.h, ... and the per-task struct they reach) from
# the tree OnePlus' sched_assist was built from (build_vendor.sh builds the whole group from one): the
# OnePlus 13's as build_vendor.sh prepared it, else the OnePlus 15's
CPU=$ROOT/src/mods8850/vendor/oplus/kernel/cpu
if find "$ROOT/out/vendor/op13/obj" -name oplus_bsp_sched_assist.ko 2>/dev/null | grep -q . \
		&& [ -f "$ROOT/out/vendormods/oplus_bsp_sched_assist.ko" ]; then
	CPU=$ROOT/out/vendor/op13/tree/vendor/oplus/kernel/cpu
fi
echo "build_walt: OnePlus' scheduler headers from $CPU"
# ... ahead of the SoC tree's include/: its sched_assist/ and frame_boost/ are links to the OnePlus
# 15's sources (sa_fair.h: android_rvh_replace_next_task_fair_handler(), the per-task struct). WALT
# was built against those with the OnePlus 13's sched_assist loaded (test-62): its call of the
# OnePlus 13's handler, which took two more arguments, corrupted its stack at the first pick
oplus_overlay "$W/oinc" "${CPU%/kernel/cpu}"
[ -f "$CPU/sched/sched_assist/sa_common.h" ] && ln -sfn "$CPU/sched/sched_assist/sa_common.h" "$W/inc/linux/sa_common.h"
[ -f "$CPU/sched/sched_assist/sa_fair.h" ] && ln -sfn "$CPU/sched/sched_assist/sa_fair.h" "$W/inc/linux/sa_fair.h"
[ -f "$CPU/sched/frame_boost/frame_group.h" ] && ln -sfn "$CPU/sched/frame_boost/frame_group.h" "$W/inc/linux/frame_group.h"
INCS="-nostdinc -I$W/oinc -I$W/inc -I$S/include -I$CPU/sched -I$CPU -idirafter $C"
# kmake <dir> <log> <extra symbols>
kmake() {
	set +e
	"${KMAKE[@]}" M="$1" modules -j"$J" KBUILD_EXTRA_SYMBOLS="$3" NOSTDINC_FLAGS="$INCS" \
		KCFLAGS="-Wno-error -include $CONF" > "$2" 2>&1
	local rc=$?
	set -e
	return $rc
}

# sched-walt: its objects as its registry entry lists them
OBJS=$(python3 -I - "$WALT_SRC/modules.bzl" <<'PY'
import re, sys
t = open(sys.argv[1]).read()
m = re.search(r'name = "kernel/sched/walt/sched-walt",.*?srcs = \[(.*?)\]', t, re.S)
print(" ".join(s.split("/")[-1][:-2] + ".o" for s in re.findall(r'"([^"]+\.c)"', m.group(1))))
PY
)
{
	echo "obj-m += sched-walt.o"
	echo "sched-walt-y := $OBJS"
	echo "ccflags-y += -I\$(src) -DCONFIG_SCHED_WALT_MODULE=1 $COPTS"
} > "$W/walt/Kbuild"
if kmake "$W/walt" "$LOG/sched-walt.log" "$SYMS" && [ -f "$W/walt/sched-walt.ko" ]; then
	cp "$W/walt/sched-walt.ko" "$OUTM/"
	echo sched-walt >> "$ROOT/out/waltmods.list"
	echo "build_walt: sched-walt: built ($(grep -c ' warning: ' "$LOG/sched-walt.log") warnings)"
else
	echo "build_walt: sched-walt: FAILED"
	grep -E ': (fatal )?error: |^ERROR: modpost|WARNING: modpost: .*undefined' "$LOG/sched-walt.log" | sed -E "s|$W/||" | sort -u | head -40 || true
	exit 1
fi

rc=0
# sched-penalty: the OnePlus 13's own, in a directory of its own next to WALT's headers
P=$W/penalty
mkdir -p "$P"
cp "$ROOT/src/msm8750/kernel/sched/walt/penalty."[ch] "$P/"
python3 -I "$ROOT/scripts/vendor_fix618.py" "$P"
{
	echo "obj-m += sched-penalty.o"
	echo "sched-penalty-y := penalty.o"
	echo "ccflags-y += -I\$(src) -I$W/walt -DCONFIG_SCHED_WALT_MODULE=1 $COPTS"
} > "$P/Kbuild"
if kmake "$P" "$LOG/sched-penalty.log" "$SYMS $W/walt/Module.symvers" && [ -f "$P/sched-penalty.ko" ]; then
	cp "$P/sched-penalty.ko" "$OUTM/"
	echo sched-penalty >> "$ROOT/out/waltmods.list"
	echo "build_walt: sched-penalty: built"
else
	echo "build_walt: sched-penalty: FAILED (sched-walt stays)"
	grep -E ': (fatal )?error: |^ERROR: modpost|WARNING: modpost: .*undefined' "$LOG/sched-penalty.log" | sed -E "s|$W/||" | sort -u | head -20 || true
	rc=1
fi

# oplus_bsp_close_loop: the OnePlus 13's, as build_vendor.sh prepared it (its 6.6 -> 6.18 sweeps), else
# from its sources; its include of WALT's header by OnePlus' tree path is WALT's here
CL=$W/close_loop
CLSRC=$ROOT/out/vendor/op13/tree/vendor/oplus/kernel/cpu/close_loop
[ -f "$CLSRC/close_loop.c" ] || CLSRC=$ROOT/src/mods8750/vendor/oplus/kernel/cpu/close_loop
mkdir -p "$CL"
cp "$CLSRC"/*.[ch] "$CL/"
python3 -I "$ROOT/scripts/vendor_fix618.py" "$CL"
sed -i -E 's|#include <(\.\./)*kernel/sched/walt/walt\.h>|#include "walt.h"\t/* op13: WALT (scripts/build_walt.sh) */|' "$CL/close_loop.c"
{
	echo "obj-m += oplus_bsp_close_loop.o"
	echo "oplus_bsp_close_loop-y := close_loop.o"
	echo "ccflags-y += -I\$(src) -I$W/walt -DCONFIG_SCHED_WALT_MODULE=1 $COPTS"
} > "$CL/Kbuild"
if kmake "$CL" "$LOG/oplus_bsp_close_loop.log" "$SYMS $W/walt/Module.symvers" && [ -f "$CL/oplus_bsp_close_loop.ko" ]; then
	cp "$CL/oplus_bsp_close_loop.ko" "$OUTM/"
	echo oplus_bsp_close_loop >> "$ROOT/out/waltmods.list"
	echo "build_walt: oplus_bsp_close_loop: built"
else
	echo "build_walt: oplus_bsp_close_loop: FAILED (WALT stays)"
	grep -E ': (fatal )?error: |^ERROR: modpost|WARNING: modpost: .*undefined' "$LOG/oplus_bsp_close_loop.log" | sed -E "s|$W/||" | sort -u | head -20 || true
	rc=1
fi
# oplus_bsp_sched_ext: HMBird II (vendor_ext/oplus_bsp_sched_ext), in place of mods8750's stub
if [ -d "$ROOT/vendor_ext/oplus_bsp_sched_ext" ]; then
	HB=$W/oplus_bsp_sched_ext
	rm -rf "$HB" && cp -r "$ROOT/vendor_ext/oplus_bsp_sched_ext" "$HB"
	ln -sfn "$C/kernel" "$W/kernel"
	python3 -I "$ROOT/scripts/vendor_fix618.py" "$HB"
	sed -i '/^ccflags-y/,$d' "$HB/Kbuild"
	echo "ccflags-y += -I\$(src) -I\$(src)/hmbird_II -I\$(src)/hmbird_CameraScene -I$CPU -I$CPU/sched/sched_assist -I$CPU/sched/frame_boost -I$W/walt -I$ROOT/src/soc/drivers/cpuidle/governors -DCONFIG_OPLUS_SYSTEM_KERNEL_QCOM=1 -DCONFIG_SCHED_WALT=1 -mno-outline-atomics -Wno-error=missing-prototypes $COPTS" >> "$HB/Kbuild"
	if kmake "$HB" "$LOG/oplus_bsp_sched_ext.log" "$SYMS $W/walt/Module.symvers" && [ -f "$HB/oplus_bsp_sched_ext.ko" ]; then
		rm -f "$ROOT/out/vendormods/oplus_bsp_sched_ext.ko"
		sed -i '/^oplus_bsp_sched_ext$/d' "$ROOT/out/vendormods.list" 2> /dev/null || true
		cp "$HB/oplus_bsp_sched_ext.ko" "$OUTM/"
		echo oplus_bsp_sched_ext >> "$ROOT/out/waltmods.list"
		echo "build_walt: oplus_bsp_sched_ext: built (HMBird II)"
	else
		echo "build_walt: oplus_bsp_sched_ext: FAILED (HMBird II)"
		grep -E ': (fatal )?error: |^ERROR: modpost|WARNING: modpost: .*undefined' "$LOG/oplus_bsp_sched_ext.log" | sed -E "s|$W/||" | sort -u | head -40 || true
		rc=1
	fi
fi
# oplus_sys_hans: ColorOS 17 native 6.18 HANS freezer (vendor_ext/oplus_sys_hans)
if [ -d "$ROOT/vendor_ext/oplus_sys_hans" ]; then
	HN=$W/oplus_sys_hans
	rm -rf "$HN" && cp -r "$ROOT/vendor_ext/oplus_sys_hans" "$HN"
	python3 -I "$ROOT/scripts/vendor_fix618.py" "$HN"
	if kmake "$HN" "$LOG/oplus_sys_hans.log" "$SYMS" && [ -f "$HN/oplus_sys_hans.ko" ]; then
		rm -f "$ROOT/out/vendormods/oplus_sys_hans.ko"
		sed -i '/^oplus_sys_hans$/d' "$ROOT/out/vendormods.list" 2> /dev/null || true
		cp "$HN/oplus_sys_hans.ko" "$OUTM/"
		echo oplus_sys_hans >> "$ROOT/out/waltmods.list"
		echo "build_walt: oplus_sys_hans: built (ColorOS 17 native 6.18)"
	else
		echo "build_walt: oplus_sys_hans: FAILED"
		grep -E ': (fatal )?error: |^ERROR: modpost|WARNING: modpost: .*undefined' "$LOG/oplus_sys_hans.log" | sed -E "s|$W/||" | sort -u | head -30 || true
		rc=1
	fi
fi
echo "build_walt: $(ls "$OUTM" | tr '\n' ' ')"
exit $rc
