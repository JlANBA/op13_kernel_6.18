#!/usr/bin/env python3
"""Adapt OnePlus 16 (SM8975 / soc8975) native Linux 6.18 WALT to Linux 7.3.11 + Rust Binder."""
import os
import re
import sys


def patch_file(path, fn):
    if not os.path.isfile(path):
        return False
    orig = open(path, encoding="utf-8", errors="surrogateescape").read()
    new = fn(orig)
    if new != orig:
        open(path, "w", encoding="utf-8", errors="surrogateescape", newline="").write(new)
        return True
    return False


def main():
    w = sys.argv[1]
    walt = os.path.join(w, "walt")
    changed = 0

    # 1. Generate walt/Kbuild from SM8975 modules.bzl
    bzl = open(os.path.join(walt, "modules.bzl"), encoding="utf-8").read()
    m = re.search(r'name = "kernel/sched/walt/sched-walt",.*?srcs = \[(.*?)\]', bzl, re.S)
    objs = " ".join(s.split("/")[-1][:-2] + ".o" for s in re.findall(r'"([^"]+\.c)"', m.group(1)))
    copts = (
        "-DCONFIG_SCHED_WALT_MODULE=1 "
        "-DCONFIG_SCHED_WALT_NR_CPUS=8 "
        "-DCONFIG_OPLUS_ADD_CORE_CTRL_MASK "
        "-DCONFIG_OPLUS_FEATURE_SCHED_ASSIST "
        "-DCONFIG_OPLUS_SCHED_HALT_MASK_PRT "
        "-DCONFIG_OPLUS_FEATURE_FRAME_BOOST "
        "-DCONFIG_OPLUS_FEATURE_SCHED_EXT "
        "-DCONFIG_OPLUS_FEATURE_GEAS "
        "-DCONFIG_OPLUS_FEATURE_CPU_CLOSE_LOOP"
    )
    kbuild = (
        "obj-m += sched-walt.o\n"
        f"sched-walt-y := {objs}\n"
        f"ccflags-y += -I$(src) {copts}\n"
    )
    open(os.path.join(walt, "Kbuild"), "w", encoding="utf-8").write(kbuild)
    changed += 1

    # 2. inc/linux/sched/walt.h: default CONFIG_SCHED_WALT_NR_CPUS=8 + static_assert + init_task
    def fix_inc_walt_h(t):
        t = t.replace(
            "#define WALT_NR_CPUS CONFIG_SCHED_WALT_NR_CPUS",
            "#ifndef CONFIG_SCHED_WALT_NR_CPUS\n#define CONFIG_SCHED_WALT_NR_CPUS 8\n#endif\n#define WALT_NR_CPUS CONFIG_SCHED_WALT_NR_CPUS",
        )
        t = t.replace(
            "(u64 *)wts == &vendor_data_pad[0] ? &init_task :\\",
            "__mptr == android_task_vendor_data(&init_task) ? &init_task :\\",
        )
        if "static_assert(sizeof(struct walt_task_struct)" not in t:
            t = t.replace(
                "#define wts_to_ts(wts)",
                "static_assert(sizeof(struct walt_task_struct) <= OP13_TASK_VENDOR_BYTES);\n\n#define wts_to_ts(wts)",
                1,
            )
        return t

    if patch_file(os.path.join(w, "inc/linux/sched/walt.h"), fix_inc_walt_h):
        changed += 1

    # 3. TRACE_INCLUDE_PATH -> .
    for hdr in ("trace.h", "perf_trace_counters.h"):
        if patch_file(
            os.path.join(walt, hdr),
            lambda t: re.sub(
                r'(#define\s+TRACE_INCLUDE_PATH\s+)\S+',
                r'\1.',
                t,
            ),
        ):
            changed += 1

    # 4. walt.h: replace fs/proc/internal.h with linux/op13_stop.h
    if patch_file(
        os.path.join(walt, "walt.h"),
        lambda t: t.replace('#include "fs/proc/internal.h"', '#include <linux/op13_stop.h>'),
    ):
        changed += 1

    # 5. sysctl.c: CONFIG_PROC_SYSCTL -> CONFIG_SYSCTL, input_boost_freq 0664
    def fix_sysctl(t):
        t = t.replace("#ifdef CONFIG_PROC_SYSCTL", "#ifdef CONFIG_SYSCTL")
        t = t.replace("#endif /* CONFIG_PROC_SYSCTL */", "#endif /* CONFIG_SYSCTL */")
        t = re.sub(
            r'(\.procname\s*=\s*"input_boost_freq",\s*\.data\s*=\s*&sysctl_input_boost_freq,\s*\.maxlen\s*=\s*[^,]+,\s*\.mode\s*=\s*)0644,',
            r'\g<1>0664,',
            t,
        )
        return t

    if patch_file(os.path.join(walt, "sysctl.c"), fix_sysctl):
        changed += 1

    # 6. input-boost.c: WQ_PERCPU | WQ_HIGHPRI
    if patch_file(
        os.path.join(walt, "input-boost.c"),
        lambda t: t.replace(
            'alloc_workqueue("inputboost_wq", WQ_HIGHPRI, 0)',
            'alloc_workqueue("inputboost_wq", WQ_PERCPU | WQ_HIGHPRI, 0)',
        ),
    ):
        changed += 1

    # 7. core_ctl.c: offline_disabled -> !cpu_is_hotpluggable(cpu)
    if patch_file(
        os.path.join(walt, "core_ctl.c"),
        lambda t: re.sub(
            r'state->disabled\s*=\s*get_cpu_device\(cpu\)\s*&&\s*\n\s*get_cpu_device\(cpu\)->offline_disabled;',
            'state->disabled = !cpu_is_hotpluggable(cpu);',
            t,
        ),
    ):
        changed += 1

    # 8. Global sweeps across all WALT .c/.h for 7.3 API changes:
    #    - .cfs.h_nr_running -> .cfs.h_nr_queued
    #    - __task_rq_unlock(rq, &rf) -> __task_rq_unlock(rq, p, &rf)
    #    - stop_one_cpu_nowait( -> op13_stop_one_cpu_nowait(
    #    - __balance_callbacks(rq) -> __balance_callbacks(rq, NULL)
    for fn in os.listdir(walt):
        if not fn.endswith((".c", ".h")):
            continue
        p = os.path.join(walt, fn)

        def sweep(t):
            t = t.replace(".cfs.h_nr_running", ".cfs.h_nr_queued")
            t = t.replace("__task_rq_unlock(rq, &rf)", "__task_rq_unlock(rq, p, &rf)")
            t = re.sub(r'\bstop_one_cpu_nowait\(', 'op13_stop_one_cpu_nowait(', t)
            t = t.replace("void __balance_callbacks(struct rq *rq);\n", "")
            t = t.replace("__balance_callbacks(rq);", "__balance_callbacks(rq, NULL);")
            return t

        if patch_file(p, sweep):
            changed += 1

    # 9. walt.c: syscore_ops (7.3), scx_enabled() guards, switching_to_scx reset, nr_cpu_ids check
    def fix_walt_c(t):
        t = t.replace("static void walt_resume(void)", "static void walt_resume(void *data)")
        t = t.replace("static int walt_suspend(void)", "static int walt_suspend(void *data)")
        if "static struct syscore walt_syscore" not in t:
            t = re.sub(
                r'(static struct syscore_ops walt_syscore_ops = \{[^}]+\};)',
                r'\1\nstatic struct syscore walt_syscore = { .ops = &walt_syscore_ops };',
                t,
                count=1,
            )
        t = t.replace("register_syscore_ops(&walt_syscore_ops);", "register_syscore(&walt_syscore);")
        t = t.replace(
            "register_trace_android_rvh___set_task_cpu(",
            "register_trace_android_rvh_set_task_cpu(",
        )
        # Guard double enqueue/dequeue WALT_BUG when scx is enabled
        t = t.replace(
            '\t\tWALT_BUG(WALT_BUG_UPSTREAM, p, "double enqueue detected: task_cpu=%d new_cpu=%d\\n",\n'
            '\t\t\t task_cpu(p), cpu_of(rq));',
            '\t\tif (!scx_enabled())\n'
            '\t\t\tWALT_BUG(WALT_BUG_UPSTREAM, p, "double enqueue detected: task_cpu=%d new_cpu=%d\\n",\n'
            '\t\t\t\t task_cpu(p), cpu_of(rq));',
        )
        t = t.replace(
            '\t\tWALT_BUG(WALT_BUG_UPSTREAM, p,\n'
            '\t\t\t"missed the delayed dequeue: task_cpu=%d deq_cpu=%d\\n",\n'
            '\t\t\ttask_cpu(p), cpu_of(rq));',
            '\t\tif (!scx_enabled())\n'
            '\t\t\tWALT_BUG(WALT_BUG_UPSTREAM, p,\n'
            '\t\t\t\t"missed the delayed dequeue: task_cpu=%d deq_cpu=%d\\n",\n'
            '\t\t\t\ttask_cpu(p), cpu_of(rq));',
        )
        t = t.replace(
            '\t\t\twalt_flag_test(p, WALT_INIT_BIT))\n'
            '\t\tWALT_BUG(WALT_BUG_UPSTREAM, p, "dequeue cpu %d not same as enqueue %d\\n",',
            '\t\t\twalt_flag_test(p, WALT_INIT_BIT) && !scx_enabled())\n'
            '\t\tWALT_BUG(WALT_BUG_UPSTREAM, p, "dequeue cpu %d not same as enqueue %d\\n",',
        )
        t = t.replace(
            '\t\tWALT_BUG(WALT_BUG_UPSTREAM, p, "double dequeue detected: task_cpu=%d deq_cpu=%d\\n",\n'
            '\t\t\t task_cpu(p), cpu_of(rq));',
            '\t\tif (!scx_enabled())\n'
            '\t\t\tWALT_BUG(WALT_BUG_UPSTREAM, p, "double dequeue detected: task_cpu=%d deq_cpu=%d\\n",\n'
            '\t\t\t\t task_cpu(p), cpu_of(rq));',
        )
        if "wts->prev_on_rq = 0;" not in t:
            t = t.replace(
                "\twts->enqueue_after_migration = 0;\n}",
                "\twts->enqueue_after_migration = 0;\n\twts->prev_on_rq = 0;\n\twts->prev_on_rq_cpu = -1;\n}",
            )
        if "if (nr_cpu_ids > WALT_NR_CPUS)" not in t:
            t = t.replace(
                "static int walt_module_init(void)\n{\n",
                "static int walt_module_init(void)\n{\n\tif (nr_cpu_ids > WALT_NR_CPUS)\n\t\treturn -E2BIG;\n",
                1,
            )
        return t

    if patch_file(os.path.join(walt, "walt.c"), fix_walt_c):
        changed += 1

    # 10. walt_cfs.c: Rust Binder hooks (op13_binder_receive / restore)
    def fix_walt_cfs(t):
        t = t.replace("#include <trace/hooks/binder.h>\n", "")
        t = t.replace('#include "drivers/android/binder_internal.h"\n', "")
        t = t.replace('#include "drivers/android/binder_trace.h"\n', "")
        t = t.replace("extern void set_next_entity(struct cfs_rq *cfs_rq, struct sched_entity *se);\n", "")
        # Replace binder_set_priority_hook + binder_restore_priority_hook with Rust Binder hooks
        new_hooks = (
            "/* The sync receiver, not the sender, is current in Rust Binder. */\n"
            "static void binder_set_priority_hook(void *data, struct task_struct *from, int *saved)\n"
            "{\n"
            "\tstruct walt_task_struct *wts = android_task_vendor_data(current);\n"
            "\tstruct walt_task_struct *sender = android_task_vendor_data(from);\n\n"
            "\tif (unlikely(walt_disabled))\n"
            "\t\treturn;\n"
            "\tif (READ_ONCE(sender->boost) == TASK_BOOST_STRICT_MAX) {\n"
            "\t\t*saved = wts->boost;\n"
            "\t\twts->boost = TASK_BOOST_STRICT_MAX;\n"
            "\t}\n"
            "\tif ((task_in_related_thread_group(from) && current->group_leader->prio < MAX_RT_PRIO) ||\n"
            "\t    walt_get_mvp_task_prio(from) == WALT_LL_MVP ||\n"
            "\t    (from->group_leader->prio < MAX_RT_PRIO && task_in_related_thread_group(current)))\n"
            "\t\twts->low_latency |= WALT_LOW_LATENCY_BINDER_BIT;\n"
            "\telse\n"
            "\t\twts->low_latency &= ~WALT_LOW_LATENCY_BINDER_BIT;\n"
            "}\n\n"
            "static void binder_restore_priority_hook(void *data, int saved)\n"
            "{\n"
            "\tstruct walt_task_struct *wts = android_task_vendor_data(current);\n\n"
            "\tif (!walt_disabled && saved != INT_MIN && wts->boost == TASK_BOOST_STRICT_MAX)\n"
            "\t\twts->boost = saved;\n"
            "}\n"
        )
        t = re.sub(
            r'static void binder_set_priority_hook\(.*?static void binder_restore_priority_hook\(.*?\n\}\n',
            new_hooks,
            t,
            count=1,
            flags=re.S,
        )
        t = t.replace(
            "register_trace_android_vh_binder_set_priority(binder_set_priority_hook, NULL);",
            "register_trace_android_vh_op13_binder_receive(binder_set_priority_hook, NULL);",
        )
        t = t.replace(
            "register_trace_android_vh_binder_restore_priority(binder_restore_priority_hook, NULL);",
            "register_trace_android_vh_op13_binder_restore(binder_restore_priority_hook, NULL);",
        )
        return t

    if patch_file(os.path.join(walt, "walt_cfs.c"), fix_walt_cfs):
        changed += 1

    # 11. mvp_locking.c: Linux 7.3 circular mutex waiter list + *already_on_list guard
    mvp_path = os.path.join(walt, "mvp_locking.c")
    if os.path.isfile(mvp_path):
        mvp_new = (
            "// SPDX-License-Identifier: GPL-2.0-only\n"
            "/*\n"
            " * Copyright (c) Qualcomm Technologies, Inc. and/or its subsidiaries.\n"
            " * Adapted for Linux 7.3 circular mutex waiter list + double-add guard.\n"
            " */\n"
            "#include <trace/hooks/dtask.h>\n"
            "#include \"kernel/locking/mutex.h\"\n"
            "#include \"walt.h\"\n\n"
            "static void android_vh_alter_mutex_list_add(void *unused, struct mutex *lock,\n"
            "\t\t\t\tstruct mutex_waiter *waiter,\n"
            "\t\t\t\tbool *already_on_list)\n"
            "{\n"
            "\tstruct walt_task_struct *wts_waiter =\n"
            "\t\t(struct walt_task_struct *)android_task_vendor_data(current);\n"
            "\tstruct mutex_waiter *pos, *first;\n"
            "\tstruct walt_task_struct *wts;\n\n"
            "\tif (unlikely(walt_disabled))\n"
            "\t\treturn;\n\n"
            "\tif (!lock || !waiter || !lock->first_waiter || *already_on_list)\n"
            "\t\treturn;\n\n"
            "\tif (!is_mvp(wts_waiter))\n"
            "\t\treturn;\n\n"
            "\t/* 7.3 uses a circular list headed by the first real waiter. */\n"
            "\tfirst = pos = lock->first_waiter;\n"
            "\tdo {\n"
            "\t\twts = (struct walt_task_struct *)\n"
            "\t\t\tandroid_task_vendor_data((struct task_struct *)(pos->task));\n"
            "\t\tif (!is_mvp(wts)) {\n"
            "\t\t\tlist_add_tail(&waiter->list, &pos->list);\n"
            "\t\t\tif (pos == first)\n"
            "\t\t\t\tlock->first_waiter = waiter;\n"
            "\t\t\t*already_on_list = true;\n"
            "\t\t\tbreak;\n"
            "\t\t}\n"
            "\t\tpos = list_next_entry(pos, list);\n"
            "\t} while (pos != first);\n"
            "}\n\n"
            "void walt_mvp_lock_ordering_init(void)\n"
            "{\n"
            "\tregister_trace_android_vh_alter_mutex_list_add(android_vh_alter_mutex_list_add, NULL);\n"
            "}\n"
        )
        open(mvp_path, "w", encoding="utf-8").write(mvp_new)
        changed += 1

    print(f"fix_op16_walt_7311: {changed} updates in {walt}")


if __name__ == "__main__":
    main()
