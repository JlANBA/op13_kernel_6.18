#!/usr/bin/env python3
"""Integrate OnePlus 13 (SM8750) OPLUS_FEATURE_DISPLAY into staged 6.18 display-drivers."""
import os
import re
import sys

def main():
    if len(sys.argv) != 2:
        print("usage: tp_oplus_display.py <display-drivers-dir>", file=sys.stderr)
        return 1
    D = sys.argv[1]

    # 1. Enable OPLUS_FEATURE_DISPLAY macros in gki_sundispconf.h
    p = os.path.join(D, "config/gki_sundispconf.h")
    s = open(p, encoding="utf-8", errors="surrogateescape").read()
    marker = "/* op13: OPLUS_FEATURE_DISPLAY (SM8750) */"
    if marker not in s:
        s += (
            f"\n{marker}\n"
            "#define OPLUS_FEATURE_DISPLAY 1\n"
            "#define OPLUS_FEATURE_DISPLAY_ADFR 1\n"
            "#define OPLUS_FEATURE_DISPLAY_HIGH_PRECISION 1\n"
            "#define OPLUS_FEATURE_DISPLAY_ONSCREENFINGERPRINT 1\n"
            "#define OPLUS_TRACKPOINT_REPORT 1\n"
            "#define OPLUS_FEATURE_TP_BASIC 1\n"
            "#define OPLUS_FEATURE_AP_UIR_DIMMING 1\n"
        )
        open(p, "w", encoding="utf-8", errors="surrogateescape").write(s)

    # 2. Add SM8750 oplus display objects & includes to msm/Kbuild
    p = os.path.join(D, "msm/Kbuild")
    s = open(p, encoding="utf-8", errors="surrogateescape").read()
    if "../oplus/SM8750/oplus_display_device.o" not in s:
        s += """
# op13: OnePlus 13 OPLUS_FEATURE_DISPLAY (SM8750)
ccflags-y += -I$(DISPLAY_ROOT)/oplus/SM8750 -I$(DISPLAY_ROOT)/oplus/SM8750/include -I$(DISPLAY_ROOT)/oplus/common/trackpoint
msm_drm-y += \\
\t../oplus/SM8750/oplus_display_utils.o \\
\t../oplus/SM8750/oplus_display_sysfs_attrs.o \\
\t../oplus/SM8750/oplus_display_dc_diming.o \\
\t../oplus/SM8750/oplus_display_ffl.o \\
\t../oplus/SM8750/oplus_display_device.o \\
\t../oplus/SM8750/oplus_display_proc.o \\
\t../oplus/SM8750/oplus_display_power.o \\
\t../oplus/SM8750/oplus_display_effect.o \\
\t../oplus/SM8750/oplus_display_device_ioctl.o \\
\t../oplus/SM8750/oplus_display_bl.o \\
\t../oplus/SM8750/oplus_display_interface.o \\
\t../oplus/SM8750/oplus_display_pwm.o \\
\t../oplus/SM8750/oplus_display_parse.o \\
\t../oplus/SM8750/oplus_display_panel_cmd.o \\
\t../oplus/SM8750/oplus_display_ext.o \\
\t../oplus/SM8750/oplus_display_esd.o \\
\t../oplus/SM8750/oplus_bl_ic_ktz8868.o \\
\t../oplus/SM8750/oplus_display_dfte.o \\
\t../oplus/SM8750/oplus_adfr.o \\
\t../oplus/SM8750/oplus_apuirdim.o \\
\t../oplus/SM8750/oplus_onscreenfingerprint.o \\
\t../oplus/SM8750/oplus_display_notify_tp.o
"""
        open(p, "w", encoding="utf-8", errors="surrogateescape").write(s)

    # 3. Stub trackpoint_report_init/exit in header (trackpoint module is already loaded separately)
    p = os.path.join(D, "oplus/common/trackpoint/oplus_trackpoint_report.h")
    s = open(p, encoding="utf-8", errors="surrogateescape").read()
    if "trackpoint_report_init" not in s:
        s = s.replace(
            "#endif",
            "static inline int trackpoint_report_init(void) { return 0; }\n"
            "static inline void trackpoint_report_exit(void) {}\n"
            "#endif",
            1,
        )
        open(p, "w", encoding="utf-8", errors="surrogateescape").write(s)

    # 4. Add display_read_status_pre/post hooks expected by mods8850 dsi_display.c
    p = os.path.join(D, "oplus/SM8750/oplus_display_interface.h")
    s = open(p, encoding="utf-8", errors="surrogateescape").read()
    if "display_read_status_pre" not in s:
        s = s.replace(
            "struct oplus_display_ops {",
            "struct oplus_display_ops {\n"
            "\tvoid (*display_read_status_pre)(struct dsi_panel *panel);\n"
            "\tvoid (*display_read_status_post)(struct dsi_panel *panel);",
            1,
        )
        open(p, "w", encoding="utf-8", errors="surrogateescape").write(s)

    # 5. Adapt update_tearcheck pointer array in SM8750/oplus_adfr.c for mods8850 sde_hw headers
    p = os.path.join(D, "oplus/SM8750/oplus_adfr.c")
    s = open(p, encoding="utf-8", errors="surrogateescape").read()
    s = s.replace("ops.update_tearcheck)", "ops.update_tearcheck[0])")
    s = s.replace("ops.update_tearcheck(", "ops.update_tearcheck[0](")
    open(p, "w", encoding="utf-8", errors="surrogateescape").write(s)

    # 6. Guard video-mode AOD call in mods8850 dsi_drm.c (OP13 AA569 is cmd-mode; SM8750 takes 1 arg)
    p = os.path.join(D, "msm/dsi/dsi_drm.c")
    s = open(p, encoding="utf-8", errors="surrogateescape").read()
    s = s.replace(
        "oplus_ofp_video_mode_aod_handle(c_bridge->display, &(c_bridge->dsi_mode));",
        "/* op13: SM8750 video-mode AOD unused on cmd-mode AA569 */",
    )
    open(p, "w", encoding="utf-8", errors="surrogateescape").write(s)

    # 7. Remove tp_op13_fix.py's standalone AOD workaround from dsi_panel.c (handled natively by OFP)
    p = os.path.join(D, "msm/dsi/dsi_panel.c")
    s = open(p, encoding="utf-8", errors="surrogateescape").read()
    s = re.sub(r'\t/\* op13: in AOD.*?\tk618_aod_light = -1;\n', '', s, flags=re.S)
    s = s.replace(
        '\t"qcom,mdss-dsi-aod-high-mode-command",\t/* op13 (scripts/tp_op13_fix.py) */\n'
        '\t"qcom,mdss-dsi-aod-low-mode-command",\n',
        '',
    )
    s = s.replace(
        '\t"qcom,mdss-dsi-aod-high-mode-command-state",\t/* op13 (scripts/tp_op13_fix.py) */\n'
        '\t"qcom,mdss-dsi-aod-low-mode-command-state",\n',
        '',
    )
    open(p, "w", encoding="utf-8", errors="surrogateescape").write(s)

    print("tp_oplus_display: enabled OnePlus 13 OPLUS_FEATURE_DISPLAY (SM8750)")
    return 0

if __name__ == "__main__":
    sys.exit(main())
