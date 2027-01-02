#!/bin/bash
# Stage only source. Can also be run without a kernel build for a patch replay.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
S=$(realpath "${1:?SOC_WORK/soc}")
W=$(realpath "${2:?empty staging directory}")
test -d "$W" && test -z "$(ls -A "$W")" || { echo "sched: need empty $W" >&2; exit 1; }
src=${SCHED_SRC:-$ROOT/src}

# Extract immutable objects even if a local checkout has been prepared in place.
extract_sched_source() {
    local repo=$src/$1 prefix=$2 out=$3 rev
    rev=$(awk -v key="src/$1" '$1 == key {print $3}' "$ROOT/configs/sources.lock")
    [[ $rev =~ ^[0-9a-f]{40}$ ]] || { echo "sched: invalid pin for $1" >&2; exit 1; }
    shift 3
    mkdir -p "$W/$out"
    git -C "$repo" archive "$rev:$prefix" "$@" | tar -x -C "$W/$out"
}
extract_sched_source mods8750 vendor/oplus/kernel/cpu cpu \
    sched/sched_assist sched/frame_boost sched/sched_tune/tune.h cpufreq_bouncing oplus_overload close_loop
extract_sched_source msm8750 kernel/sched/walt penalty penalty.c penalty.h
extract_sched_source hmbird vendor_ext/oplus_bsp_sched_ext hmbird .
mkdir -p "$W/walt" "$W/inc/linux/sched"
WALT_8975=0
if [[ "${OP13_WALT_8975:-1}" == 1 && -d "$ROOT/src/soc8975/kernel/sched/walt" ]]; then
    WALT_8975=1
    cp "$ROOT/src/soc8975/include/linux/sched/walt.h" "$W/inc/linux/sched/"
    cp "$ROOT/src/soc8975/kernel/sched/walt/"*.[ch] "$W/walt/"
    cp "$ROOT/src/soc8975/kernel/sched/walt/modules.bzl" "$W/walt/"
else
    cp "$S/include/linux/sched/walt.h" "$W/inc/linux/sched/"
    cp "$S"/kernel/sched/walt/*.[ch] "$W/walt/"
fi
cd "$W"
export GIT_CEILING_DIRECTORIES="$(dirname "$W")"
# No OP15 task headers or board /proc-only sched_ext driver in the overlay.
cp hmbird/hmbird_common.h cpu/sched/sched_assist/
# The vendor archives use CRLF here. Keep patches portable on LF checkouts.
sed -i 's/\r$//' cpu/sched/sched_assist/sa_ddl.[ch] penalty/penalty.[ch]
if [[ "$WALT_8975" == 1 ]]; then
    git -c core.whitespace=cr-at-eol apply --exclude='walt/*' --exclude='inc/linux/sched/walt.h' --check "$ROOT/scripts/sched-7311.patch"
    git -c core.whitespace=cr-at-eol apply --exclude='walt/*' --exclude='inc/linux/sched/walt.h' "$ROOT/scripts/sched-7311.patch"
    python3 -I "$ROOT/scripts/walt_fix.py" --soc8975 "$W/walt"
    python3 -I "$ROOT/scripts/fix_op16_walt_7311.py" "$W"
else
    git -c core.whitespace=cr-at-eol apply --check "$ROOT/scripts/sched-7311.patch"
    git -c core.whitespace=cr-at-eol apply "$ROOT/scripts/sched-7311.patch"
fi
python3 -I - "$W/hmbird/hmbird_kfunc.c" <<'PY'
from pathlib import Path
import sys
p = Path(sys.argv[1])
t = p.read_text(encoding="utf-8")
if "scx_bpf_cpu_rq" not in t:
    old1 = "__bpf_kfunc void hb_bpf_disallow_run_rq(struct task_struct *task)\n{\n\thmbird_disallow_run_rq(task);\n}\n\n__bpf_kfunc_end_defs();"
    new1 = (
        "__bpf_kfunc void hb_bpf_disallow_run_rq(struct task_struct *task)\n"
        "{\n\thmbird_disallow_run_rq(task);\n}\n\n"
        "/* Linux 7.3 compat: upstream removed scx_bpf_cpu_rq from kernel/sched/ext.c */\n"
        "__bpf_kfunc struct rq *scx_bpf_cpu_rq(s32 cpu)\n"
        "{\n\tif (cpu < 0 || cpu >= nr_cpu_ids || !cpu_possible(cpu))\n\t\treturn NULL;\n\treturn cpu_rq(cpu);\n}\n\n"
        "__bpf_kfunc_end_defs();"
    )
    assert old1 in t, "hb_bpf_disallow_run_rq block not found"
    t = t.replace(old1, new1, 1)
    old2 = "BTF_ID_FLAGS(func, hb_bpf_disallow_run_rq);"
    assert old2 in t, "BTF_ID_FLAGS hb_bpf_disallow_run_rq not found"
    t = t.replace(old2, old2 + "\nBTF_ID_FLAGS(func, scx_bpf_cpu_rq);", 1)
    # Restore 6.18-compatible plain flags on dsq kfuncs (C body safely null-checks dsq)
    for fn in ("hb_bpf_find_user_dsq", "hb_bpf_dsq_next_task", "hb_bpf_dsq_first_task"):
        t = t.replace(f"BTF_ID_FLAGS(func, {fn}, KF_RCU_PROTECTED | KF_RET_NULL);", f"BTF_ID_FLAGS(func, {fn});")
    t = t.replace(
        "__bpf_kfunc struct task_struct *hb_bpf_dsq_next_task(struct scx_dispatch_q *dsq, struct task_struct *cur)\n{",
        "__bpf_kfunc struct task_struct *hb_bpf_dsq_next_task(struct scx_dispatch_q *dsq, struct task_struct *cur)\n{\n\tif (!dsq)\n\t\treturn NULL;",
        1,
    )
    t = t.replace(
        "__bpf_kfunc struct task_struct *hb_bpf_dsq_first_task(struct scx_dispatch_q *dsq)\n{\n\treturn hb_bpf_dsq_next_task(dsq, NULL);\n}",
        "__bpf_kfunc struct task_struct *hb_bpf_dsq_first_task(struct scx_dispatch_q *dsq)\n{\n\tif (!dsq)\n\t\treturn NULL;\n\treturn hb_bpf_dsq_next_task(dsq, NULL);\n}",
        1,
    )
    p.write_text(t, encoding="utf-8")
    print("stage_sched_7311: added Linux 7.3 scx_bpf_cpu_rq + 6.18 dsq compat to hmbird_kfunc.c")
PY
test -s walt/Kbuild && test -s hmbird/Kbuild && test -s cpu/sched/sched_assist/Kbuild || exit 1
ln -s ../../cpu/sched/sched_assist/sa_common.h inc/linux/sa_common.h
ln -s ../../cpu/cpufreq_bouncing/cpufreq_bouncing.h inc/linux/cpufreq_bouncing.h
ln -s ../../cpu/oplus_overload/task_overload.h inc/linux/task_overload.h
