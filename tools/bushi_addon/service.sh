#!/system/bin/sh
MODDIR="${0%/*}"
. "$MODDIR/bin/common.sh" || exit 1

CTL="$MODDIR/bin/bushi_ctl.sh"
set_status() {
    klog "$1"
    # The tags are fixed strings. Keep the module description and credits intact.
    sed -i "s|^description=\\(\\[[^]]*\\] *\\)\\{0,1\\}|description=[$1] |" "$MODDIR/module.prop"
}

enabled "$MODDIR" || exit 0
if ! supported; then
    set_status "已自动暂停，仅支持 PJZ110 的 7.3 内核"
    exit 0
fi
while [ "$(getprop sys.boot_completed)" != 1 ]; do sleep 2; done
enabled "$MODDIR" || exit 0

sh "$CTL" apply_tuning
sh "$CTL" thermal_apply
(sleep 25; enabled "$MODDIR" && sh "$CTL" apply_tuning) &

for lun in /sys/bus/scsi/devices/0:0:0:*; do
    [ -w "$lun/power/autosuspend_delay_ms" ] && [ -w "$lun/power/control" ] || continue
    if [ "${lun##*/}" = "0:0:0:0" ]; then
        delay_ms=6000
    else
        delay_ms=1000
    fi
    echo "$delay_ms" > "$lun/power/autosuspend_delay_ms" && echo auto > "$lun/power/control"
done

# Late-boot top-app uclamp boost (after urcc init) + allowlist state_synced release (other proxy rails can crash).
(
    sleep 45
    enabled "$MODDIR" || exit 0
    echo 1 > /dev/cpuctl/top-app/cpu.uclamp.latency_sensitive 2>/dev/null || true
    echo 10 > /dev/cpuctl/top-app/cpu.uclamp.min 2>/dev/null || true
    boot_flag DEEP_SLEEP_SYNC || exit 0
    for _p in \
        16500000.rsc:drv@2:rpmh-regulator-cxlvl \
        16500000.rsc:drv@2:rpmh-regulator-mxlvl \
        16500000.rsc:drv@2:rpmh-regulator-mmcxlvl \
        16500000.rsc:drv@2:rpmh-regulator-ldog3 \
        16500000.rsc:drv@2:rpmh-regulator-ldoi3 \
        16500000.rsc:drv@2:rpmh-regulator-ldob12 \
        16500000.rsc:drv@2:rpmh-regulator-ldob13 \
        1600000.interconnect \
        16e0000.interconnect \
        24100000.interconnect \
        soc:interconnect@0 \
        soc:interconnect@1 \
        100000.clock-controller; do
        _sf="/sys/bus/platform/devices/$_p/state_synced"
        [ -f "$_sf" ] && [ "$(cat "$_sf" 2>/dev/null)" = "0" ] && printf "1" > "$_sf" 2>/dev/null || true
    done
) &

if release_matches; then
    set_status "调优已生效"
    boot_companion cvchg service &
    boot_companion uvctl service &
else
    set_status "调优已生效，快充/解容因内核版本不匹配已暂停"
    klog "当前内核 $(uname -r)，驱动需要 $EXPECTED_RELEASE"
fi
sh "$CTL" svooc_daemon >/dev/null 2>&1 &
