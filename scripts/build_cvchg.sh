#!/bin/bash
# Optional KernelSU companion for PJZ110. Build after build_bootimg.sh.
# Keep the controller, hooks and policy out of the AK3 and the boot ramdisk.
set -eo pipefail
. "$(dirname "$0")/env.sh"
. "$ROOT/scripts/companion.sh" cvchg

# Pin the upstream controller and its matching kernel source. No GKI CRC overrides.
if [[ ${OP13_POWER_TARGET:-exp3} == ksu2 || ${OP13_POWER_TARGET:-exp3} == release ]]; then
    tag=v2.4.2
    rev=52838e627748ccc56dcde0d173e56cb3b21dcae9
    zip_sha=7eccfc87fc6f8f8dee5c2033254f46c2d71c3c91fefdeba8a2e25dc3dc4b62a1
    src_sha=efc5347df93b1a0748eb5dc47b2cdafbceb9bc76a10d8de49e29ad681fdbcc68
else
    tag=v2.4.1
    rev=6edaf07cb7540ab004e1fe5aec2642fb018c25ee
    zip_sha=8425b7d4850cc980ddadbc2e2e53c9c1fa886619d90985ddb6475c058d049d9d
    src_sha=51251f167dd48c9bc395dcaea8141e8f4b39fab1e643f77b6742e869b17dba50
fi
download upstream.zip "$zip_sha" \
    "https://github.com/aapplle/op13-cvchg/releases/download/$tag/cvchg-universal-$tag.zip"
download cvchg.c "$src_sha" \
    "https://raw.githubusercontent.com/aapplle/op13-cvchg/$rev/src/cvchg.c"
download LICENSE 8177f97513213526df2cf6184d8ff986c675afb514d4e68a404010521b880643 \
    "https://raw.githubusercontent.com/aapplle/op13-cvchg/$rev/LICENSE"

build_companion vote puc2_strategy_register puc_strategy_get_data oplus_ufcs_monitor_work \
    oplus_ufcs_gauge_update_work oplus_pps_monitor_work oplus_pps_charge_allow_check oplus_chg_adsp_ufcs_pdo_set \
    oplus_voocphy_set_fastchg_current oplus_voocphy_reset_variables oplus_voocphy_set_txbuff \
    oplus_voocphy_set_status_and_notify_ap oplus_voocphy_ap_event_handle oplus_mms_gauge_real_temp \
    oplus_vooc_check_temp_range oplus_vooc_is_allow_fast_chg oplus_voocphy_check_fastchg_real_allow

# v2.4.x selects bin/cvchg.ko by major.minor. Bind both entry points to
# the exact build so an OTA or a kernel swap cannot silently select it.
cd "$pkg"
sed -i "1a [ \"\$(cat /proc/sys/kernel/osrelease)\" = '$release' ] || abort 'Requires $release'\n[ \"\$(getprop ro.product.model)\" = PJZ110 ] || abort 'Requires PJZ110'" customize.sh
sed -i "1a [ \"\$(cat /proc/sys/kernel/osrelease)\" = '$release' ] || exit 0\n[ \"\$(getprop ro.product.model)\" = PJZ110 ] || exit 0" service.sh post-fs-data.sh
# The daemon identifies its own processes by the exact bin/cvchg path.
# Keep that binary intact, and route WebUI actions through the checked shim.
grep -Fq '/bin/cvchg webui ' webroot/app.js
sed -i 's|/bin/cvchg webui |/bin/webui.sh |g' webroot/app.js
sed -i "1a [ \"\$(cat /proc/sys/kernel/osrelease)\" = '$release' ] \&\& [ \"\$(getprop ro.product.model)\" = PJZ110 ] || exit 1" bin/webui.sh
chmod 0755 bin/webui.sh
sed -i "s/Rust 统一多机型版/$release 专用版/; s/多 KMI 内核钩子/专用内核钩子/" customize.sh
sed -i "s/^name=.*/name=cvchg ($release)/; s/^version=.*/version=$tag-bushi/; s/多 KMI 内核钩子/专用内核钩子/" module.prop
for file in customize.sh service.sh post-fs-data.sh uninstall.sh bin/webui.sh; do sh -n "$file"; done
printf 'Upstream https://github.com/aapplle/op13-cvchg/commit/%s\nKernel %s\n' "$rev" "$release" > BUILD.txt
pack_companion
