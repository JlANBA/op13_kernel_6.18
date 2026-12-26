#!/usr/bin/env python3
"""OP13 (SM8750 / gen80000_gmu.bin) compatibility and benign boot-log fixes
for the native Linux 6.18 OnePlus 16 (SM8975 / mods8975) graphics-kernel.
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
    print(f"tp_kgsl8975_fix: {n} changes in {kgsl_dir}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
