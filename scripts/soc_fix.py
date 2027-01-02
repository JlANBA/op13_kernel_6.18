#!/usr/bin/env python3
"""soc_fix.py <soc> <kernel>: the SoC repo's 6.12 -> 6.18 fixes the reference port did not need
(it built canoe's module set for kalama; these are modules the OnePlus 13 loads). Run after the
reference's k618_fix618.py, on a fresh checkout each build. Idempotent."""

import os
import shutil
import subprocess
import sys

# files the SoC repo carries in a 6.12 copy where the kernel's own 6.18 one is the right source
FROM_KERNEL = [
    # the 6.12 copy's match callbacks take a non-const pointer (6.18's device_match_t: const void *)
    "drivers/hwmon/hwmon.c",
]

# (file, old, new)
EDITS = [
    # the OnePlus 13's alert slider (oplus_bsp_tri_key) registers as TRI_STATE_KEY_FOR_SEC too, a
    # client the OnePlus 13's own 6.6 header has after POGOPIN and the SM8850 one does not. Every user
    # of the enum (SoC, techpacks, OnePlus modules) is built from this header, so it is added here
    ("include/linux/soc/qcom/panel_event_notifier.h",
     "\tPANEL_EVENT_NOTIFIER_CLIENT_POGOPIN,\n",
     "\tPANEL_EVENT_NOTIFIER_CLIENT_POGOPIN,\n\tPANEL_EVENT_NOTIFIER_CLIENT_TRI_STATE_KEY_FOR_SEC,\n"),
    # nr_irqs is no longer exported in 6.18; irq_get_nr_irqs() is
    ("drivers/soc/qcom/gic_intr_routing.c", "i < nr_irqs;", "i < irq_get_nr_irqs();"),
    # the reference's key-manager step before the first wrapped key (ice.c, k618_ice_hwkm_setup) is
    # its 5.15 kalama driver's: the OnePlus 13's own qcom_ice and tmecom-intf have no such step
    # (tmecom-intf exports only tmecom_process_request / tmelog_process_request). On sun it blocked
    # every key (test-25, without tmecom-intf) and hung vold's first one (test-26, with it). Off,
    # with qcom_ice.k618_tpkey=1 to bring it back
    ("drivers/soc/qcom/ice.c",
     "static int k618_ice_hwkm_setup(struct qcom_ice *ice)\n{\n",
     "static bool k618_tpkey;\nmodule_param(k618_tpkey, bool, 0444);\n\n"
     "static int k618_ice_hwkm_setup(struct qcom_ice *ice)\n{\n\tif (!k618_tpkey)\n\t\treturn 0;\t/* op13: scripts/soc_fix.py */\n"),
    # sdhci-msm (stock first stage): the kernel's sdhci-cqhci.h, included first, pulls in the
    # kernel's cqhci.h, whose guard then hides the SoC's own (its cqhci_host_ops has
    # enhanced_strobe_mask, the kernel's does not) -- the SoC's first
    ("drivers/mmc/host/sdhci-msm.c",
     "#include \"drivers/mmc/host/sdhci-cqhci.h\"\n#include \"drivers/mmc/host/sdhci-pltfm.h\"\n#include \"cqhci.h\"\n",
     "#include \"cqhci.h\"\t/* op13: the SoC's, ahead of the kernel's (scripts/soc_fix.py) */\n"
     "#include \"drivers/mmc/host/sdhci-cqhci.h\"\n#include \"drivers/mmc/host/sdhci-pltfm.h\"\n"),
    # sdhci-msm: the host is device-managed since 6.16 (devm_mmc_alloc_host); sdhci_pltfm_free() is
    # gone and nothing is left to free (SoC build: "call to undeclared function 'sdhci_pltfm_free'")
    ("drivers/mmc/host/sdhci-msm.c",
     "\tsdhci_pltfm_free(pdev);\n",
     "\t/* op13: devm host (6.16+), nothing to free (scripts/soc_fix.py) */\n"),
    # the reference's Xiaomi UFS sysfs nodes (ufs-qcom-mi.c: ufs_monitor, ufscld, which Xiaomi's ROM
    # reads) do not belong on the OnePlus 13: out of the probe and remove of its storage driver
    ("drivers/ufs/host/ufs-qcom.c",
     "/* k618: the Xiaomi sysfs nodes (ufs_monitor, ufscld) the ROM reads; see that file */\n#include \"ufs-qcom-mi.c\"\n",
     "/* op13: no Xiaomi UFS nodes (scripts/soc_fix.py) */\n"),
    ("drivers/ufs/host/ufs-qcom.c",
     "\t/* k618: ufs_monitor now, ufscld once the async scan has found the device */\n"
     "\tk618_ufs_mi_probe(platform_get_drvdata(pdev));\n",
     "\t/* op13: no Xiaomi UFS nodes (scripts/soc_fix.py) */\n"),
    ("drivers/ufs/host/ufs-qcom.c", "\n\tk618_ufs_mi_remove(hba);\n\tufshcd_remove(hba);",
     "\n\tufshcd_remove(hba);\t/* op13: no Xiaomi UFS nodes */"),
    # a failed SPMI transaction: Qualcomm's copy adds a WARN_ON(1) backtrace to the error line. The
    # stock DT describes a PMIC at SID 0xd the OnePlus 13 does not have: its probe fails reading the
    # revision (-EIO, as on the stock kernel) and the backtrace came with it every boot (test-70).
    # The error line stays
    ("drivers/spmi/spmi-pmic-arb.c",
     "\t\t\t\t\t__func__, sid, addr, status, offset);\n\t\t\t\tWARN_ON(1);\n\t\t\t\treturn -EIO;\n",
     "\t\t\t\t\t__func__, sid, addr, status, offset);\n"
     "\t\t\t\t/* op13: the error line is enough (scripts/soc_fix.py) */\n\t\t\t\treturn -EIO;\n"),
    # an SMC that TrustZone parks on a wait queue: the thread waits until TrustZone wakes it, which
    # for si_core's ADCI thread (a thread lent to TrustZone) is whenever TrustZone has work for it --
    # possibly never. Uninterruptible, it was reported as hung every 2 minutes and kept the load
    # average 1 higher (test-70); TASK_IDLE is the same wait without either
    ("drivers/firmware/qcom/qcom_scm-smc.c",
     "\t\t\t\twait_for_completion(wq);\n\t\t\t\tfill_wq_resume_args(smc, smc_call_ctx);\n",
     "\t\t\t\twait_for_completion_state(wq, TASK_IDLE);\t/* op13 (scripts/soc_fix.py) */\n"
     "\t\t\t\tfill_wq_resume_args(smc, smc_call_ctx);\n"),
    # DMOF's per-CPU threads (cpudmof/N) wait for a request from its sysfs file, which may never
    # come, in TASK_KILLABLE: uninterruptible, so all eight sat in D, looked hung in every task dump
    # and kept the load average 8 higher (test-71). A kernel thread gets no SIGKILL, so TASK_IDLE
    # is the same wait without either
    ("drivers/soc/qcom/qti_dmof_scmi.c",
     "\t\twait_event_killable(fds->waitq[cpu], per_cpu(need_ack, cpu));\n",
     "\t\twait_event_idle(fds->waitq[cpu], per_cpu(need_ack, cpu));\t/* op13 (scripts/soc_fix.py) */\n"),
    # 6.18 LTS moved the Michael MIC (TKIP) from mac80211 into cfg80211: net/mac80211/michael.[ch]
    # are gone, net/wireless/michael-mic.c exports michael_mic() (include/linux/ieee80211.h), as the
    # kernel's own Makefiles build it. The SoC repo's lists of the two modules' sources follow (its
    # copies of the kernel files, and the modules' sources): "No rule to make target
    # 'net/mac80211/michael.o'" stopped every SoC module (test-72's first build)
    ("common_sources.bzl", '    "net/mac80211/michael.c",\n    "net/mac80211/michael.h",\n', ""),
    ("common_sources.bzl", '    "net/wireless/pmsr.c",\n',
     '    "net/wireless/michael-mic.c",\n    "net/wireless/pmsr.c",\n'),
    ("net/mac80211/modules.bzl",
     '            "net/mac80211/michael.c",\n            "net/mac80211/michael.h",\n', ""),
    ("net/wireless/modules.bzl", '            "net/wireless/pmsr.c",\n',
     '            "net/wireless/michael-mic.c",\n            "net/wireless/pmsr.c",\n'),
    # 6.18 LTS calls a domain's iotlb_sync only when the unmap's gather holds a range
    # (iommu_iotlb_sync(): iotlb_gather->start < end). Qualcomm's SMMU never adds one -- its page
    # tables clear the PTEs and leave the whole TLB flush to iotlb_sync -- so after 6.18.65 no unmap
    # was flushed: a reused IOVA still translated to its old page. IPA's mobile-data ring was read
    # through such a stale entry, its first TRE invalid, the channel in error as it started (test-72,
    # test-73: panic 12.6 s into boot). The unmapped range goes into the gather, and the flush runs
    # after every unmap again, as before 6.18.65
    ("drivers/iommu/arm/arm-smmu/arm-smmu.c",
     "\tret = ops->unmap_pages(ops, iova, pgsize, pgcount, gather);\n\tif (ret)\n",
     "\tret = ops->unmap_pages(ops, iova, pgsize, pgcount, gather);\n"
     "\tif (ret && gather)\t/* op13: so iommu_iotlb_sync() flushes (scripts/soc_fix.py) */\n"
     "\t\tiommu_iotlb_gather_add_range(gather, iova, ret);\n\tif (ret)\n"),
    # 6.18's blk-crypto calls the standard key type RAW
    ("drivers/mmc/host/cqhci-crypto.c", "profile->key_types_supported = BLK_CRYPTO_KEY_TYPE_STANDARD;",
     "profile->key_types_supported = BLK_CRYPTO_KEY_TYPE_RAW;"),
    # ColorOS 17.0.2.300 dtbo marks dsm_partition_2_mem (0x89300000) status = "disabled" so
    # of_reserved_mem returns those 10.5 MB to Linux RAM; skip disabled memory-region nodes
    # instead of calling qcom_scm_assign_mem() to lock live HLOS RAM away from Linux
    ("drivers/remoteproc/qcom_q6v5_pas.c",
     "\t\tif (!node) {\n"
     "\t\t\tdev_err(adsp->dev, \"missing shareable memory-region %d\\n\", offset);\n"
     "\t\t\treturn -EINVAL;\n"
     "\t\t}\n\n"
     "\t\tret = of_address_to_resource(node, 0, &r);\n",
     "\t\tif (!node) {\n"
     "\t\t\tdev_err(adsp->dev, \"missing shareable memory-region %d\\n\", offset);\n"
     "\t\t\treturn -EINVAL;\n"
     "\t\t}\n\n"
     "\t\tif (!of_device_is_available(node)) {\n"
     "\t\t\tof_node_put(node);\n"
     "\t\t\tcontinue;\n"
     "\t\t}\n\n"
     "\t\tret = of_address_to_resource(node, 0, &r);\n"),
    ("drivers/remoteproc/qcom_q6v5_pas.c",
     "\tfor (offset = 0; offset < adsp->region_assign_count; ++offset) {\n"
     "\t\tperm.vmid = QCOM_SCM_VMID_HLOS;\n",
     "\tfor (offset = 0; offset < adsp->region_assign_count; ++offset) {\n"
     "\t\tif (!adsp->region_assign_size[offset])\n"
     "\t\t\tcontinue;\n"
     "\t\tperm.vmid = QCOM_SCM_VMID_HLOS;\n"),
    # Trim OPLUS debug leftover in qcom-hv-haptics that promoted every dev_dbg() to dev_err()
    # (1400+ lines of vibration dmesg spam every few minutes)
    ("drivers/input/misc/qcom-hv-haptics.c",
     "#ifdef OPLUS_FEATURE_CHG_BASIC\n"
     "#undef dev_dbg\n"
     "#define dev_dbg dev_err\n"
     "#endif",
     "#if 0 /* op13: keep dev_dbg as debug, avoid dmesg spam on every tap vibration */\n"
     "#undef dev_dbg\n"
     "#define dev_dbg dev_err\n"
     "#endif"),
    ("drivers/input/misc/qcom-hv-haptics.c",
     "\t\tdev_err(chip->dev, \"aac fill time %d\\n\", fill);",
     "\t\tdev_dbg(chip->dev, \"aac fill time %d\\n\", fill);"),
    # 6.18 keeps a boot-on GDSC powered until sync_state(); Qualcomm clock controllers never clear stay_on,
    # keeping power domains alive at standby (fixes 25-40 mA idle drain, from palazik 70e74d7)
    ("drivers/clk/qcom/gdsc.c",
     "\tif (sc->flags & ALWAYS_ON)\n\t\tsc->pd.flags |= GENPD_FLAG_ALWAYS_ON;\n",
     "\tsc->pd.flags |= GENPD_FLAG_NO_STAY_ON;\t/* op13: 6.18's stay_on */\n"
     "\tif (sc->flags & ALWAYS_ON)\n\t\tsc->pd.flags |= GENPD_FLAG_ALWAYS_ON;\n"),
    # CoreSight AMBA dynamic funnel/replicator: amba_pm_runtime_suspend/resume already manages
    # pcdev->pclk (shared qdss clock). Calling coresight_get_enable_apb_pclk() for AMBA devices
    # in shared probe() caused double clk_disable_unprepare(qdss) WARN floods on every suspend.
    ("drivers/hwtracing/coresight/coresight-funnel.c",
     "\tdrvdata->pclk = coresight_get_enable_apb_pclk(dev);\n"
     "\tif (IS_ERR(drvdata->pclk))\n"
     "\t\treturn -ENODEV;\n",
     "\tif (dev_is_platform(dev)) {\t/* op13: AMBA bus already manages pcdev->pclk (qdss) */\n"
     "\t\tdrvdata->pclk = coresight_get_enable_apb_pclk(dev);\n"
     "\t\tif (IS_ERR(drvdata->pclk))\n"
     "\t\t\treturn -ENODEV;\n"
     "\t}\n"),
    # Keep a suspended funnel suspended across s2idle (from palazik/dev e675a546e7 / walunt236 38fcad6)
    ("drivers/hwtracing/coresight/coresight-funnel.c",
     "\tSET_RUNTIME_PM_OPS(funnel_runtime_suspend, funnel_runtime_resume, NULL)\n",
     "\tSET_RUNTIME_PM_OPS(funnel_runtime_suspend, funnel_runtime_resume, NULL)\n"
     "\tSET_NOIRQ_SYSTEM_SLEEP_PM_OPS(pm_runtime_force_suspend, pm_runtime_force_resume)\t/* op13 */\n"),
    ("drivers/hwtracing/coresight/coresight-replicator.c",
     "\tdrvdata->pclk = coresight_get_enable_apb_pclk(dev);\n"
     "\tif (IS_ERR(drvdata->pclk))\n"
     "\t\treturn -ENODEV;\n",
     "\tif (dev_is_platform(dev)) {\t/* op13: AMBA bus already manages pcdev->pclk (qdss) */\n"
     "\t\tdrvdata->pclk = coresight_get_enable_apb_pclk(dev);\n"
     "\t\tif (IS_ERR(drvdata->pclk))\n"
     "\t\t\treturn -ENODEV;\n"
     "\t}\n"),
    ("drivers/hwtracing/coresight/coresight-stm.c",
     "\tdrvdata->pclk = coresight_get_enable_apb_pclk(dev);\n"
     "\tif (IS_ERR(drvdata->pclk))\n"
     "\t\treturn -ENODEV;\n",
     "\tif (dev_is_platform(dev)) {\t/* op13: AMBA bus already manages pcdev->pclk (qdss) */\n"
     "\t\tdrvdata->pclk = coresight_get_enable_apb_pclk(dev);\n"
     "\t\tif (IS_ERR(drvdata->pclk))\n"
     "\t\t\treturn -ENODEV;\n"
     "\t}\n"),
    # Qualcomm's SCMI vendor protocol asks for a 128-byte reply. 6.18's mailbox transport carries at
    # most 104 (SCMI_SHMEM_MAX_PAYLOAD_SIZE; 6.6: 128) and xfer_get_init() refuses more with -ERANGE,
    # so every message to the CPUCP failed before it was sent: "qcom,memlat: Failed to configure common
    # events: -34", and with it memlat's CPUCP monitors, c1dcvs, the LLCC heuristics, MPAM and the PMU
    # map. 0 is the transport's own maximum (origin daea185 / walunt236 3701d34)
    ("drivers/firmware/arm_scmi/qcom_scmi_vendor.c",
     "#define\tSCMI_MAX_TX_RX_SIZE\t\t128\n",
     "#define\tSCMI_MAX_TX_RX_SIZE\t\t0\t/* op13: the transport's maximum (scripts/soc_fix.py) */\n"),
    # qsmmuv500_impl_init() already treats non-zero from qsmmuv500_tbu_register() as -EPROBE_DEFER
    # (e.g. 16f2000.anoc_1_qtb waiting for interconnect -517 until ~1.69s). Printing dev_err + -EINVAL
    # on every deferred retry falsely spams "TBU failed probe, QSMMUV500 cannot continue!" 23+ times.
    ("drivers/iommu/arm/arm-smmu/arm-smmu-qcom.c",
     '\tif (!dev->driver_data) {\n\t\tdev_err(dev, "TBU failed probe, QSMMUV500 cannot continue!\\n");\n\t\treturn -EINVAL;\n\t}\n',
     '\tif (!dev->driver_data) {\n\t\tdev_dbg(dev, "TBU not yet probed, deferring QSMMUV500\\n");\n\t\treturn -EPROBE_DEFER;\n\t}\n'),
    # Native rpmh-regulator sync_state (palazik e554cce, issue #5): release all safe rails'
    # boot proxy votes once sdam@7000 + regulator-ocp-notifier bind, keeping GFX/MXC/L11B
    # (releasing those three crashes with Minidump).
    ("drivers/regulator/rpmh-regulator.c",
     "static struct platform_driver rpmh_regulator_driver = {\n",
     "/* op13: three rails keep their boot vote (scripts/soc_fix.py) */\n"
     "static void op13_rpmh_regulator_sync_state(struct device *dev)\n"
     "{\n"
     "\tstatic const char * const keep[] = { \"gfx.lvl\", \"mxc.lvl\", \"ldob11\" };\n"
     "\tconst char *name;\n\n"
     "\tif (!of_property_read_string(dev->of_node, \"qcom,resource-name\", &name) &&\n"
     "\t    match_string(keep, ARRAY_SIZE(keep), name) >= 0)\n"
     "\t\treturn;\n\n"
     "\tregulator_proxy_consumer_sync_state(dev);\n"
     "}\n\n"
     "static struct platform_driver rpmh_regulator_driver = {\n"),
    ("drivers/regulator/rpmh-regulator.c",
     "\t\t.sync_state\t= regulator_proxy_consumer_sync_state,\n",
     "\t\t.sync_state\t= op13_rpmh_regulator_sync_state,\n"),
]

# files the generic 6.18 API rules (scripts/vendor_fix618.py) are run on: SoC modules the stock
# lists load that only those changes keep from building (const bin_attribute, devm_gpio_request)
VENDOR_FIX = ["drivers/soc/qcom/qfprom-sys.c", "drivers/spi/q2spi-msm-geni.c"]


def main(argv):
    args = [a for a in argv[1:] if not a.startswith("--")]
    is_8975 = "--soc8975" in argv[1:]
    soc, kernel = args[0], args[1]
    n = 0
    for rel in FROM_KERNEL:
        src, dst = os.path.join(kernel, rel), os.path.join(soc, rel)
        if is_8975 and not os.path.exists(dst):
            continue
        if open(src, "rb").read() != open(dst, "rb").read():
            shutil.copyfile(src, dst)
            n += 1
    for rel, old, new in EDITS:
        path = os.path.join(soc, rel)
        if is_8975 and not os.path.isfile(path):
            continue
        text = open(path, encoding="utf-8", errors="surrogateescape").read()
        # (made already: the new text is there; for a removal, the old text is gone)
        if new and new in text:
            continue
        if old in text:
            open(path, "w", encoding="utf-8", errors="surrogateescape", newline="").write(text.replace(old, new))
            n += 1
        elif new:
            if is_8975:
                continue
            print(f"soc_fix: {rel}: text to change not found", file=sys.stderr)
            return 1
    if is_8975:
        import re as _re
        cs = os.path.join(soc, "common_sources.bzl")
        if os.path.isfile(cs):
            t = open(cs, encoding="utf-8", errors="surrogateescape").read()
            cut = t.find("\nunpack_archive = rule(")
            if cut != -1:
                open(cs, "w", encoding="utf-8", errors="surrogateescape", newline="").write(t[:cut] + "\n")
                n += 1
        # Strip multi-line load(...) calls in modules.bzl (k618_soc_kbuild.py only strips single-line load())
        for dp, _, fns in os.walk(soc):
            for fn in fns:
                if fn == "modules.bzl" or fn.endswith("_modules.bzl"):
                    fp = os.path.join(dp, fn)
                    t = open(fp, encoding="utf-8", errors="surrogateescape").read()
                    nt = _re.sub(r'(?m)^load\(\n[^)]*\)\n', '', t)
                    nt = _re.sub(r'(?m)^[ \t]*registry\.register_hook\(.*\)\n', '', nt)
                    if nt != t:
                        open(fp, "w", encoding="utf-8", errors="surrogateescape", newline="").write(nt)
                        n += 1
        # 6.18.21 -> 6.18.71 API deltas in SM8975 native 6.18 SoC tree:
        soc8975_regex_edits = [
            # qcom-cpufreq-hw: boost moved to cpufreq core + set_boost callback
            ("drivers/cpufreq/qcom-cpufreq-hw.c",
             r"\tif \(policy_has_boost_freq\(policy\)\) \{\n\t\tret = cpufreq_enable_boost_support\(\);\n"
             r"\t\tif \(ret\)\n\t\t\tdev_warn\(cpu_dev, \"failed to enable boost: %d\\n\", ret\);\n\t\}\n\n",
             ""),
            ("drivers/cpufreq/qcom-cpufreq-hw.c",
             r"(\t\.boost_enabled\t= true,\n)(?!\t\.set_boost)",
             r"\1\t.set_boost\t= cpufreq_boost_set_sw,\n"),
            # 6.18.32 dwc3_ep: dep->regs removed; DWC3_DEPCMDPAR*/DEPCMD take dep->number
            ("drivers/usb/dwc3/dwc3-msm-core.c",
             r"dwc3_msm_ep_(writel|readl)\(dep->regs, (DWC3_DEPCMDPAR[0-2]|DWC3_DEPCMD)([,)])",
             r"dwc3_msm_ep_\1(dep->dwc->regs, \2(dep->number)\3"),
            ("drivers/usb/dwc3/dwc3-msm-core.c",
             r"DWC3_DEP_BASE\(dep->number\) \+ DWC3_DEPCMD\)",
             r"DWC3_DEPCMD(dep->number))"),
            # lt9611uxc: drm_connector_helper_funcs.mode_valid takes const struct drm_display_mode *
            ("drivers/gpu/drm/bridge/lt9611uxc.c",
             r"(lt9611uxc_connector_mode_valid\(\n\tstruct drm_connector \*connector, )struct drm_display_mode \*drm_mode\)",
             r"\1const struct drm_display_mode *drm_mode)"),
            # lt9611uxc: 6.18 drm_bridge_funcs.attach takes (bridge, encoder, flags)
            ("drivers/gpu/drm/bridge/lt9611uxc.c",
             r"lt9611uxc_bridge_attach\(struct drm_bridge \*bridge, enum drm_bridge_attach_flags flags\)",
             r"lt9611uxc_bridge_attach(struct drm_bridge *bridge, struct drm_encoder *encoder, enum drm_bridge_attach_flags flags)"),
            # gh_rm_polling: include soc8975's own rsc_mgr.h (src/common has an older rsc_mgr.h with same guard)
            ("drivers/virt/gunyah/gh_rm_polling.c",
             r'(#include "gh_rm_drv_private\.h"\n)(?!#include "gh_rsc_mgr_8975\.h")',
             r'\1#include "gh_rsc_mgr_8975.h"\n'),
            # ufs-qcom: restore commented-out upstream #ifdef CONFIG_OPLUS_UFS_DRIVER guards
            ("drivers/ufs/host/ufs-qcom.c",
             r"//#ifdef CONFIG_OPLUS_UFS_DRIVER",
             r"#ifdef CONFIG_OPLUS_UFS_DRIVER"),
            ("drivers/ufs/host/ufs-qcom.c",
             r"//#endif",
             r"#endif"),
            ("drivers/ufs/host/ufs-qcom.c",
             r"\tufs_oplus_init_sdev\(sdev\);",
             r"#ifdef CONFIG_OPLUS_UFS_DRIVER\n\tufs_oplus_init_sdev(sdev);\n#endif"),
            # msm_memshare: restore commented-out upstream #ifdef OPLUS_FEATURE_MDLOG_BUFFERSIZE guards
            ("drivers/soc/qcom/memshare/msm_memshare.c",
             r"//#ifdef OPLUS_FEATURE_MDLOG_BUFFERSIZE",
             r"#ifdef OPLUS_FEATURE_MDLOG_BUFFERSIZE"),
            ("drivers/soc/qcom/memshare/msm_memshare.c",
             r"//#endif",
             r"#endif"),
            # qcom_q6v5: mdmreason_set is in an external OPLUS debug module not linked at SoC build time
            ("drivers/remoteproc/qcom_q6v5.c",
             r"extern void mdmreason_set\(char \*buf\);",
             r"static inline void mdmreason_set(char *buf) { (void)buf; }"),
        ]
        for rel, pat, rep in soc8975_regex_edits:
            fp = os.path.join(soc, rel)
            if os.path.isfile(fp):
                t = open(fp, encoding="utf-8", errors="surrogateescape").read()
                nt = _re.sub(pat, rep, t)
                if nt != t:
                    open(fp, "w", encoding="utf-8", errors="surrogateescape", newline="").write(nt)
                    n += 1
        # Copy soc8975's rsc_mgr.h under a unique name/guard so gh_rm_polling.c doesn't pick up src/common's older one
        rmh_src = os.path.join(soc, "drivers/virt/gunyah/rsc_mgr.h")
        rmh_dst = os.path.join(soc, "drivers/virt/gunyah/gh_rsc_mgr_8975.h")
        if os.path.isfile(rmh_src):
            t = open(rmh_src, encoding="utf-8", errors="surrogateescape").read()
            t = t.replace("__GUNYAH_RSC_MGR_PRIV_H", "__GUNYAH_RSC_MGR_8975_H")
            cut = t.find("\nstruct gunyah_rm_vm_exited_payload")
            if cut != -1:
                t = t[:cut] + "\n#endif\n"
            open(rmh_dst, "w", encoding="utf-8", errors="surrogateescape", newline="").write(t)
            n += 1
        # net/wireless/reg.diff targets 6.18.21 reg.c and conflicts on 6.18.71; use kernel's reg.c directly
        reg_diff = os.path.join(soc, "net/wireless/reg.diff")
        if os.path.isfile(reg_diff) and os.path.getsize(reg_diff) > 0:
            open(reg_diff, "w").write("")
            n += 1
    # the generic 6.18 API rules, on the files that need them only
    if not is_8975:
        vf = [os.path.join(soc, rel) for rel in VENDOR_FIX if os.path.exists(os.path.join(soc, rel))]
        if vf:
            subprocess.run([sys.executable, "-I", os.path.join(os.path.dirname(os.path.abspath(__file__)),
                            "vendor_fix618.py")] + vf, check=True)
    print(f"soc_fix: {n} changes")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
