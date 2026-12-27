#!/usr/bin/env python3
"""OP13 (SM8750 / gen80000_gmu.bin) compatibility, benign boot-log fixes and
M16 Adreno 830 live GPU ARC undervolt for the native Linux 6.18 OnePlus 16
(SM8975 / mods8975) graphics-kernel.
"""
import os
import re
import sys

EDITS = [
    # OP13's stock gen80000_gmu.bin has no CLX table (removed in gpu_as_op13 below)
    ("adreno_gen8_hfi.c",
     "\tif (WARN_ON(!gen8_core->clx_tbl)) {\n",
     "\tif (!gen8_core->clx_tbl) {\t/* op13: no CLX table (tp_kgsl8975_fix.py) */\n"),
    # OP13's stock gen80000_gmu.bin uses H2F_MSG_START version 0 without dcvs_profile_addr
    ("adreno_hfi.h",
     "\tu32 gmu_context_queue_addr;\n\tu32 dcvs_profile_addr;\n} __packed;",
     "\tu32 gmu_context_queue_addr;\n\t/* op13: no dcvs_profile_addr (SM8750 GMU firmware) */\n} __packed;"),
    ("adreno_gen8_hwsched_hfi.c",
     "\tcmd.version = 1;\n\tcmd.dcvs_profile_addr = GMU_BUF_ADDR(md);\n",
     "\t/* op13: version 0 and no dcvs_profile_addr for stock SM8750 GMU firmware */\n"
     "\t(void)md;\n"),
    # Benign first-boot warnings on OP13 stock gen80000_gmu.bin:
    # 1) HW fences are disabled on this platform (-EINVAL/-22) -> dev_dbg
    ("kgsl_sync.c",
     "\t\tdev_err(device->dev, \"HW fences not supported: %d\\n\",\n",
     "\t\tdev_dbg(device->dev, \"HW fences not supported: %d\\n\",\n"),
    # 2) One-time HFI error 8 (HandleHfiCommand) during first-boot GMU init before
    # GMU_PRIV_FIRST_BOOT_DONE is set -> dev_dbg; runtime errors & recovery untouched.
    ("adreno_gen8_hfi.c",
     "\tdev_err(GMU_PDEV_DEV(device), \"HFI Error Received: %d %d %.16s\\n\",\n"
     "\t\t\t((cmd->error_code >> 16) & 0xffff),\n"
     "\t\t\t(cmd->error_code & 0xffff),\n"
     "\t\t\t(char *) cmd->data);\n",
     "\tif (((cmd->error_code >> 16) & 0xffff) == 8 &&\n"
     "\t\t\t!test_bit(GMU_PRIV_FIRST_BOOT_DONE, &gmu->flags))\n"
     "\t\tdev_dbg(GMU_PDEV_DEV(device), \"HFI Error Received: %d %d %.16s\\n\",\n"
     "\t\t\t\t((cmd->error_code >> 16) & 0xffff),\n"
     "\t\t\t\t(cmd->error_code & 0xffff),\n"
     "\t\t\t\t(char *) cmd->data);\n"
     "\telse\n"
     "\t\tdev_err(GMU_PDEV_DEV(device), \"HFI Error Received: %d %d %.16s\\n\",\n"
     "\t\t\t\t((cmd->error_code >> 16) & 0xffff),\n"
     "\t\t\t\t(cmd->error_code & 0xffff),\n"
     "\t\t\t\t(char *) cmd->data);\n"),
    # Preserve geas_update_gpu_params export expected by OP13's oplus_bsp_geas_system.ko
    ("kgsl_bus.c",
     "static u32 _ab_buslevel_update(struct kgsl_pwrctrl *pwr,\n",
     "struct gpu_params {\n"
     "\tint imin;\n\tint imax;\n\tint amin;\n\tint amax;\n"
     "\tint ascale;\n\tint fmin;\n\tint fmax;\n\tint resv[2];\n"
     "};\n"
     "int geas_update_gpu_params(struct gpu_params *data)\n"
     "{\n\treturn 0;\n}\n"
     "EXPORT_SYMBOL(geas_update_gpu_params);\n\n"
     "static u32 _ab_buslevel_update(struct kgsl_pwrctrl *pwr,\n"),
]


def gpu_as_op13(kgsl_dir):
    path = os.path.join(kgsl_dir, "adreno-gpulist.h")
    text = open(path, encoding="utf-8", errors="surrogateescape").read()
    n = 0

    def fix(m):
        nonlocal n
        b = m.group(0)
        b2 = b.replace("ADRENO_GMU_THERMAL_MITIGATION |", "")
        b2 = b2.replace("ADRENO_GMU_THERMAL_MITIGATION,", "")
        b2 = re.sub(r"\n\t\.(cl_no_ft_timeout_ms|therm_profile|clx_tbl) =[^\n]*,", "", b2)
        if b2 != b:
            n += 1
        return b2

    text = re.sub(
        r"static const struct adreno_gen8_core adreno_gpu_core_gen8_0_[01] = \{.*?\n\};",
        fix, text, flags=re.S,
    )
    if n:
        open(path, "w", encoding="utf-8", errors="surrogateescape", newline="").write(text)
    return n


def _ins_after(fn, anchor, insert, marker):
    return (fn, anchor, anchor + insert, marker)


def _ins_before(fn, anchor, insert, marker):
    return (fn, anchor, insert + anchor, marker)


# M16: Adreno 830 Live Zero-Reboot KonaBess GPU Undervolt + Self-Healing Auto-Rollback.
# Ported from walunt/main:opt/vendor_fix.py (commits 432485e, 0ed777f) with anchors matching
# the native Linux 6.18 SM8975 (mods8975) graphics-kernel sources. cpu_bw_table's early-return
# condition in this tree carries "!pwr->update_dcvs_table &&", unlike the reference anchor.
M16_EDITS = [
    _ins_after(
        "adreno_gen8_rpmh.c",
        '#include "kgsl_device.h"\n',
        "#include <linux/delay.h>\n"
        "#include <linux/moduleparam.h>\n"
        "#include <linux/string.h>\n\n"
        "/* op13 fork: chaos M16 live hot-reload Adreno 830 GPU UV engine (tp_kgsl8975_fix.py) */\n"
        "static int chaos_gpu_uv_step;\n"
        "module_param_named(gpu_uv_step, chaos_gpu_uv_step, int, 0444);\n"
        "MODULE_PARM_DESC(gpu_uv_step,\n"
        "\t\"Boot-time Adreno 830 GX ARC corner step-down: 0=stock (default), 1..6=step-down\");\n\n"
        "bool chaos_gpu_perf_tbl_dirty;\n"
        "static bool chaos_uv_inited;\n"
        "static bool chaos_uv_active;\n"
        "static u32 chaos_uv_rollbacks;\n"
        "static u32 chaos_uv_num_lvls;\n"
        "static u32 chaos_uv_arc_num;\n"
        "static u16 chaos_uv_arc_vals[32];\n"
        "static u16 chaos_uv_orig_vlvl[MAX_GX_LEVELS];\n\n"
        "void chaos_uv_auto_rollback(struct adreno_device *adreno_dev);\n"
        "void chaos_gpu_uv_fault_rollback(struct adreno_device *adreno_dev);\n"
        "ssize_t chaos_gpu_uv_sysfs_show(struct kgsl_device *device, char *buf);\n"
        "ssize_t chaos_gpu_uv_sysfs_store(struct kgsl_device *device, const char *buf, size_t count);\n\n"
        "static u16 chaos_uv_snap_arc(u16 req, u16 min_vlvl, u16 max_vlvl)\n"
        "{\n"
        "\tu32 k;\n"
        "\tu16 up = 0, down = 0;\n"
        "\tbool have_up = false, have_down = false;\n\n"
        "\tif (req < min_vlvl)\n"
        "\t\treq = min_vlvl;\n"
        "\tif (req > max_vlvl)\n"
        "\t\treq = max_vlvl;\n"
        "\tfor (k = 0; k < chaos_uv_arc_num; k++) {\n"
        "\t\tu16 arc = chaos_uv_arc_vals[k];\n\n"
        "\t\tif (arc < min_vlvl || arc > max_vlvl)\n"
        "\t\t\tcontinue;\n"
        "\t\tif (arc >= req && (!have_up || arc < up)) {\n"
        "\t\t\tup = arc;\n"
        "\t\t\thave_up = true;\n"
        "\t\t}\n"
        "\t\tif (arc <= req && (!have_down || arc > down)) {\n"
        "\t\t\tdown = arc;\n"
        "\t\t\thave_down = true;\n"
        "\t\t}\n"
        "\t}\n"
        "\tif (have_up)\n"
        "\t\treturn up;\n"
        "\tif (have_down)\n"
        "\t\treturn down;\n"
        "\treturn max_vlvl;\n"
        "}\n\n"
        "static u16 chaos_uv_step_down(u16 orig, int step, u16 min_vlvl)\n"
        "{\n"
        "\tint k;\n\n"
        "\tif (step <= 0 || chaos_uv_arc_num <= 2 || orig <= min_vlvl)\n"
        "\t\treturn orig;\n"
        "\tfor (k = 0; k < (int)chaos_uv_arc_num; k++) {\n"
        "\t\tif (chaos_uv_arc_vals[k] >= orig)\n"
        "\t\t\tbreak;\n"
        "\t}\n"
        "\tif (k < (int)chaos_uv_arc_num && k > 1) {\n"
        "\t\tint nk = max(1, k - step);\n"
        "\t\tu16 nv = chaos_uv_snap_arc(chaos_uv_arc_vals[nk], min_vlvl, orig);\n\n"
        "\t\tif (nv >= orig)\n"
        "\t\t\treturn orig;\n"
        "\t\treturn nv;\n"
        "\t}\n"
        "\treturn orig;\n"
        "}\n",
        "chaos M16 live hot-reload Adreno 830 GPU UV engine",
    ),
    _ins_after(
        "adreno_gen8_rpmh.c",
        "\t/* Fill the vlvl tables. GMU power levels are in ascending order */\n"
        "\tfor (i = 1; i < table->gpu_level_num; i++) {\n"
        "\t\tvlvl_tbl[i] = pwr->pwrlevels[pwr->num_pwrlevels - i].voltage_level;\n"
        "\t\tcx_vlvl_tbl[i] = pwr->pwrlevels[pwr->num_pwrlevels - i].cx_level;\n"
        "\t}\n",
        "\n\t/* op13 fork: chaos M16 record stock DT vlvl + cmd-db gfx.lvl ARC corners */\n"
        "\tif (!chaos_uv_inited && pri_rail && pri_rail->num > 1) {\n"
        "\t\tu32 k;\n\n"
        "\t\tchaos_uv_arc_num = min_t(u32, pri_rail->num, ARRAY_SIZE(chaos_uv_arc_vals));\n"
        "\t\tfor (k = 0; k < chaos_uv_arc_num; k++)\n"
        "\t\t\tchaos_uv_arc_vals[k] = pri_rail->val[k];\n"
        "\t\tchaos_uv_num_lvls = min_t(u32, pwr->num_pwrlevels, MAX_GX_LEVELS);\n"
        "\t\tfor (k = 0; k < chaos_uv_num_lvls; k++)\n"
        "\t\t\tchaos_uv_orig_vlvl[k] = pwr->pwrlevels[k].voltage_level;\n"
        "\t\tchaos_uv_inited = true;\n"
        "\t\tif (chaos_gpu_uv_step > 0 && chaos_uv_num_lvls > 1) {\n"
        "\t\t\tint uv = clamp(chaos_gpu_uv_step, 1, 6);\n"
        "\t\t\tu16 min_vlvl = chaos_uv_orig_vlvl[chaos_uv_num_lvls - 1];\n"
        "\t\t\tu32 start_lv = (uv == 1) ? 1 : 0;\n\n"
        "\t\t\tfor (k = start_lv; k + 1 < chaos_uv_num_lvls; k++) {\n"
        "\t\t\t\tu16 orig = chaos_uv_orig_vlvl[k];\n"
        "\t\t\t\tu16 nv = chaos_uv_step_down(orig, uv, min_vlvl);\n\n"
        "\t\t\t\tif (nv < orig) {\n"
        "\t\t\t\t\tpwr->pwrlevels[k].voltage_level = nv;\n"
        "\t\t\t\t\tchaos_uv_active = true;\n"
        "\t\t\t\t\tpr_info(\"kgsl: chaos M16 boot uv_step=%d lvl@%u %uMHz vlvl %u->%u\\n\",\n"
        "\t\t\t\t\t\tuv, k, pwr->pwrlevels[k].gpu_freq / 1000000, orig, nv);\n"
        "\t\t\t\t}\n"
        "\t\t\t}\n"
        "\t\t\tfor (i = 1; i < table->gpu_level_num; i++)\n"
        "\t\t\t\tvlvl_tbl[i] = pwr->pwrlevels[pwr->num_pwrlevels - i].voltage_level;\n"
        "\t\t}\n"
        "\t}\n",
        "chaos M16 record stock DT vlvl",
    ),
    _ins_after(
        "adreno_gen8_rpmh.c",
        "\tret = build_bw_table(adreno_dev);\n"
        "\tif (ret)\n"
        "\t\tdev_err(adreno_dev->dev.dev, \"Failed to build bw table\\n\");\n\n"
        "\treturn ret;\n"
        "}\n",
        "\n/* op13 fork: chaos M16 live hot-reload sysfs + fault auto-rollback */\n"
        "struct chaos_uv_req {\n"
        "\tu16 next_vlvl[MAX_GX_LEVELS];\n"
        "\tbool active;\n"
        "\tint ret;\n"
        "};\n\n"
        "static void chaos_uv_apply_cb(struct adreno_device *adreno_dev, void *priv)\n"
        "{\n"
        "\tstruct kgsl_device *device = KGSL_DEVICE(adreno_dev);\n"
        "\tstruct kgsl_pwrctrl *pwr = &device->pwrctrl;\n"
        "\tstruct chaos_uv_req *req = priv;\n"
        "\tu16 prev_vlvl[MAX_GX_LEVELS];\n"
        "\tu32 i;\n\n"
        "\tfor (i = 0; i < chaos_uv_num_lvls; i++) {\n"
        "\t\tprev_vlvl[i] = pwr->pwrlevels[i].voltage_level;\n"
        "\t\tpwr->pwrlevels[i].voltage_level = req->next_vlvl[i];\n"
        "\t}\n"
        "\treq->ret = build_dcvs_table(adreno_dev);\n"
        "\tif (req->ret) {\n"
        "\t\tfor (i = 0; i < chaos_uv_num_lvls; i++)\n"
        "\t\t\tpwr->pwrlevels[i].voltage_level = prev_vlvl[i];\n"
        "\t\tbuild_dcvs_table(adreno_dev);\n"
        "\t\treturn;\n"
        "\t}\n"
        "\tchaos_uv_active = req->active;\n"
        "\tWRITE_ONCE(chaos_gpu_perf_tbl_dirty, true);\n"
        "\tpr_info(\"kgsl: chaos M16 live GPU UV %s (coldboot queued)\\n\",\n"
        "\t\tchaos_uv_active ? \"applied\" : \"reset to stock\");\n"
        "}\n\n"
        "void chaos_uv_auto_rollback(struct adreno_device *adreno_dev)\n"
        "{\n"
        "\tstruct kgsl_device *device = KGSL_DEVICE(adreno_dev);\n"
        "\tstruct kgsl_pwrctrl *pwr = &device->pwrctrl;\n"
        "\tu32 i;\n\n"
        "\tif (!chaos_uv_inited || !chaos_uv_active)\n"
        "\t\treturn;\n"
        "\tfor (i = 0; i < chaos_uv_num_lvls; i++)\n"
        "\t\tpwr->pwrlevels[i].voltage_level = chaos_uv_orig_vlvl[i];\n"
        "\tchaos_uv_active = false;\n"
        "\tchaos_uv_rollbacks++;\n"
        "\tif (build_dcvs_table(adreno_dev) == 0)\n"
        "\t\tWRITE_ONCE(chaos_gpu_perf_tbl_dirty, true);\n"
        "\tpr_warn(\"kgsl: chaos M16 GPU fault under custom UV -> auto-rolled back to stock (rollbacks=%u)\\n\",\n"
        "\t\tchaos_uv_rollbacks);\n"
        "}\n\n"
        "void chaos_gpu_uv_fault_rollback(struct adreno_device *adreno_dev)\n"
        "{\n"
        "\tchaos_uv_auto_rollback(adreno_dev);\n"
        "}\n\n"
        "ssize_t chaos_gpu_uv_sysfs_show(struct kgsl_device *device, char *buf)\n"
        "{\n"
        "\tstruct kgsl_pwrctrl *pwr = &device->pwrctrl;\n"
        "\tssize_t len = 0;\n"
        "\tu32 i;\n\n"
        "\tkgsl_mutex_lock(&device->mutex);\n"
        "\tif (!chaos_uv_inited) {\n"
        "\t\tkgsl_mutex_unlock(&device->mutex);\n"
        "\t\treturn scnprintf(buf, PAGE_SIZE, \"status=uninitialized\\n\");\n"
        "\t}\n"
        "\tlen += scnprintf(buf + len, PAGE_SIZE - len,\n"
        "\t\t\"active=%d rollbacks=%u levels=%u arc_corners:\",\n"
        "\t\tchaos_uv_active ? 1 : 0, chaos_uv_rollbacks, chaos_uv_num_lvls);\n"
        "\tfor (i = 1; i < chaos_uv_arc_num && len < PAGE_SIZE - 16; i++)\n"
        "\t\tlen += scnprintf(buf + len, PAGE_SIZE - len, \" %u\", chaos_uv_arc_vals[i]);\n"
        "\tlen += scnprintf(buf + len, PAGE_SIZE - len, \"\\n\");\n"
        "\tfor (i = 0; i < chaos_uv_num_lvls && len < PAGE_SIZE - 64; i++) {\n"
        "\t\tlen += scnprintf(buf + len, PAGE_SIZE - len,\n"
        "\t\t\t\"lvl@%2u %4uMHz orig=%3u cur=%3u\\n\",\n"
        "\t\t\ti, pwr->pwrlevels[i].gpu_freq / 1000000,\n"
        "\t\t\tchaos_uv_orig_vlvl[i], pwr->pwrlevels[i].voltage_level);\n"
        "\t}\n"
        "\tkgsl_mutex_unlock(&device->mutex);\n"
        "\treturn len;\n"
        "}\n\n"
        "ssize_t chaos_gpu_uv_sysfs_store(struct kgsl_device *device, const char *buf, size_t count)\n"
        "{\n"
        "\tstruct adreno_device *adreno_dev = ADRENO_DEVICE(device);\n"
        "\tstruct kgsl_pwrctrl *pwr = &device->pwrctrl;\n"
        "\tstruct chaos_uv_req req;\n"
        "\tchar kbuf[256], *s;\n"
        "\tu16 min_vlvl;\n"
        "\tu32 i;\n"
        "\tint ret = 0, tries;\n\n"
        "\tif (!chaos_uv_inited || chaos_uv_num_lvls < 2)\n"
        "\t\treturn -ENODEV;\n"
        "\tif (count == 0 || count >= sizeof(kbuf))\n"
        "\t\treturn -EINVAL;\n"
        "\tmemcpy(kbuf, buf, count);\n"
        "\tkbuf[count] = '\\0';\n"
        "\ts = strim(kbuf);\n"
        "\tmin_vlvl = chaos_uv_orig_vlvl[chaos_uv_num_lvls - 1];\n"
        "\tmemset(&req, 0, sizeof(req));\n\n"
        "\tkgsl_mutex_lock(&device->mutex);\n"
        "\tfor (i = 0; i < chaos_uv_num_lvls; i++)\n"
        "\t\treq.next_vlvl[i] = pwr->pwrlevels[i].voltage_level;\n"
        "\tkgsl_mutex_unlock(&device->mutex);\n\n"
        "\tif (!strcmp(s, \"reset\") || !strcmp(s, \"0\")) {\n"
        "\t\tfor (i = 0; i < chaos_uv_num_lvls; i++)\n"
        "\t\t\treq.next_vlvl[i] = chaos_uv_orig_vlvl[i];\n"
        "\t} else if (!strncmp(s, \"step \", 5)) {\n"
        "\t\tunsigned int step = 0;\n\n"
        "\t\tif (kstrtouint(strim(s + 5), 10, &step) || step > 8)\n"
        "\t\t\treturn -EINVAL;\n"
        "\t\tfor (i = 0; i < chaos_uv_num_lvls; i++) {\n"
        "\t\t\tif (step == 0 || i + 1 == chaos_uv_num_lvls)\n"
        "\t\t\t\treq.next_vlvl[i] = chaos_uv_orig_vlvl[i];\n"
        "\t\t\telse\n"
        "\t\t\t\treq.next_vlvl[i] = chaos_uv_step_down(chaos_uv_orig_vlvl[i], (int)step, min_vlvl);\n"
        "\t\t}\n"
        "\t} else if (!strncmp(s, \"set \", 4)) {\n"
        "\t\tunsigned int lvl = 0, vlvl = 0;\n\n"
        "\t\tif (sscanf(s + 4, \"%u %u\", &lvl, &vlvl) != 2 || lvl >= chaos_uv_num_lvls)\n"
        "\t\t\treturn -EINVAL;\n"
        "\t\treq.next_vlvl[lvl] = chaos_uv_snap_arc((u16)vlvl, min_vlvl, chaos_uv_orig_vlvl[lvl]);\n"
        "\t} else if (!strncmp(s, \"table \", 6)) {\n"
        "\t\tchar *p = strim(s + 6), *tok;\n"
        "\t\tu32 idx = 0;\n\n"
        "\t\twhile ((tok = strsep(&p, \", \")) != NULL) {\n"
        "\t\t\tunsigned int v = 0;\n\n"
        "\t\t\tif (!*tok)\n"
        "\t\t\t\tcontinue;\n"
        "\t\t\tif (idx >= chaos_uv_num_lvls || kstrtouint(tok, 10, &v))\n"
        "\t\t\t\treturn -EINVAL;\n"
        "\t\t\treq.next_vlvl[idx] = chaos_uv_snap_arc((u16)v, min_vlvl, chaos_uv_orig_vlvl[idx]);\n"
        "\t\t\tidx++;\n"
        "\t\t}\n"
        "\t\tif (idx != chaos_uv_num_lvls)\n"
        "\t\t\treturn -EINVAL;\n"
        "\t} else {\n"
        "\t\treturn -EINVAL;\n"
        "\t}\n\n"
        "\tfor (i = 0; i < chaos_uv_num_lvls; i++) {\n"
        "\t\tif (req.next_vlvl[i] != chaos_uv_orig_vlvl[i]) {\n"
        "\t\t\treq.active = true;\n"
        "\t\t\tbreak;\n"
        "\t\t}\n"
        "\t}\n\n"
        "\tfor (tries = 0; tries < 5; tries++) {\n"
        "\t\treq.ret = 0;\n"
        "\t\tret = adreno_power_cycle(adreno_dev, chaos_uv_apply_cb, &req);\n"
        "\t\tif (ret != -ETIMEDOUT)\n"
        "\t\t\tbreak;\n"
        "\t\tmsleep(25);\n"
        "\t}\n"
        "\tif (ret)\n"
        "\t\treturn ret;\n"
        "\treturn req.ret ? req.ret : (ssize_t)count;\n"
        "}\n",
        "chaos M16 live hot-reload sysfs + fault auto-rollback",
    ),
    _ins_after(
        "adreno_gen8_hfi.c",
        "int gen8_hfi_send_gpu_perf_table(struct adreno_device *adreno_dev)\n{\n",
        "\t/* op13 fork: chaos M16 force HFI perf-table repack on live UV update */\n"
        "\textern bool chaos_gpu_perf_tbl_dirty;\n",
        "chaos M16 force HFI perf-table repack on live UV update",
    ),
    _ins_before(
        "adreno_gen8_hfi.c",
        "\t/* Already setup, so just send cmd */\n"
        "\tif (!pwr->update_dcvs_table && cmd->hdr)\n",
        "\tif (READ_ONCE(chaos_gpu_perf_tbl_dirty)) {\n"
        "\t\tcmd->hdr = 0;\n"
        "\t\tWRITE_ONCE(chaos_gpu_perf_tbl_dirty, false);\n"
        "\t}\n\n",
        "if (READ_ONCE(chaos_gpu_perf_tbl_dirty))",
    ),
    _ins_after(
        "adreno_gen8_gmu.c",
        "\t\tWARN(1, \"OOB request %s timed out\\n\", oob_to_str(req));\n"
        "\t\tret = -ETIMEDOUT;\n",
        "\t\t/* op13 fork: chaos M16 rollback custom GPU UV on GMU OOB stall */\n"
        "\t\t{\n"
        "\t\t\textern void chaos_gpu_uv_fault_rollback(struct adreno_device *adreno_dev);\n"
        "\t\t\tchaos_gpu_uv_fault_rollback(adreno_dev);\n"
        "\t\t}\n",
        "chaos M16 rollback custom GPU UV on GMU OOB stall",
    ),
    _ins_before(
        "adreno_gen8_hwsched.c",
        "\t/*\n"
        "\t * When we reset, we want to coldboot incase any scratch corruption\n"
        "\t * has occurred before we faulted.\n"
        "\t */\n"
        "\tgmu_core_mark_for_coldboot(KGSL_DEVICE(adreno_dev));\n",
        "\t/* op13 fork: chaos M16 auto-rollback custom GPU UV on fault */\n"
        "\t{\n"
        "\t\textern void chaos_gpu_uv_fault_rollback(struct adreno_device *adreno_dev);\n"
        "\t\tchaos_gpu_uv_fault_rollback(adreno_dev);\n"
        "\t}\n\n",
        "chaos M16 auto-rollback custom GPU UV on fault",
    ),
    _ins_after(
        "adreno_sysfs.c",
        "static DEVICE_ATTR_RO(gpufault_procs);\n",
        "\n/* op13 fork: chaos M16 live GPU UV sysfs node */\n"
        "extern ssize_t chaos_gpu_uv_sysfs_show(struct kgsl_device *device, char *buf);\n"
        "extern ssize_t chaos_gpu_uv_sysfs_store(struct kgsl_device *device, const char *buf, size_t count);\n\n"
        "static ssize_t chaos_gpu_uv_show(struct device *dev, struct device_attribute *attr, char *buf)\n"
        "{\n"
        "\treturn chaos_gpu_uv_sysfs_show(dev_get_drvdata(dev), buf);\n"
        "}\n\n"
        "static ssize_t chaos_gpu_uv_store(struct device *dev, struct device_attribute *attr,\n"
        "\t\t\t\t  const char *buf, size_t count)\n"
        "{\n"
        "\treturn chaos_gpu_uv_sysfs_store(dev_get_drvdata(dev), buf, count);\n"
        "}\n"
        "static DEVICE_ATTR_RW(chaos_gpu_uv);\n",
        "chaos M16 live GPU UV sysfs node",
    ),
    _ins_after(
        "adreno_sysfs.c",
        "\t&dev_attr_gpufault_procs.attr,\n",
        "\t&dev_attr_chaos_gpu_uv.attr,\n",
        "&dev_attr_chaos_gpu_uv.attr,",
    ),
]


def m16_edits(kgsl_dir):
    n = 0
    for fn, old, new, marker in M16_EDITS:
        path = os.path.join(kgsl_dir, fn)
        text = open(path, encoding="utf-8", errors="surrogateescape").read()
        if marker in text:
            continue
        count = text.count(old)
        if count != 1:
            sys.exit(
                f"tp_kgsl8975_fix: {fn}: M16 anchor found {count} times "
                f"(expected 1): {old.strip()[:70]!r}"
            )
        open(path, "w", encoding="utf-8", errors="surrogateescape", newline="").write(
            text.replace(old, new, 1)
        )
        n += 1
    return n


def main(argv):
    kgsl_dir = argv[1]
    n = 0
    for fn, old, new in EDITS:
        path = os.path.join(kgsl_dir, fn)
        text = open(path, encoding="utf-8", errors="surrogateescape").read()
        if new in text:
            continue
        if old not in text:
            sys.exit(f"tp_kgsl8975_fix: {fn}: expected text not found")
        open(path, "w", encoding="utf-8", errors="surrogateescape", newline="").write(
            text.replace(old, new)
        )
        n += 1
    n += gpu_as_op13(kgsl_dir)
    n += m16_edits(kgsl_dir)
    print(f"tp_kgsl8975_fix: {n} changes in {kgsl_dir}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
