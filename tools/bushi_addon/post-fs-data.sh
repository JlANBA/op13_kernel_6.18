#!/system/bin/sh
MODDIR="${0%/*}"
. "$MODDIR/bin/common.sh" || exit 1

enabled "$MODDIR" && supported || exit 0
mkdir -p "$LOG_DIR"
# Session and thermal markers describe kernel state from one boot only.
rm -f "$MODDIR/data/.active_session" "$MODDIR/data/.tz_cache" \
    "$MODDIR/data/.thermal_active" "$MODDIR/data/.thermal_tripped" "$MODDIR/data/.svooc_active"

# Protect 7.3 kernel modules from ColorOS scripts attempting to rmmod or insmod stock 6.6 .ko
# NOTE: Never bind-mount over symlinks (e.g. /vendor/bin/modprobe -> toolbox), which would shadow toolbox itself.
GUARD="$MODDIR/bin/wlan_ko_guard.sh"
if [ -f "$GUARD" ]; then
	chmod 0755 "$GUARD" 2>/dev/null || true
	chcon u:object_r:vendor_file:s0 "$GUARD" 2>/dev/null || true
	for target in /odm/bin/wlan_ko_insmod.sh /odm/bin/wififtm; do
		[ -f "$target" ] && [ ! -L "$target" ] && mount --bind "$GUARD" "$target" 2>/dev/null || true
	done
fi
DR_GUARD="$MODDIR/bin/data_record_guard.sh"
if [ -f "$DR_GUARD" ] && [ -f /odm/bin/insmod_oplus_data_record.sh ] && [ ! -L /odm/bin/insmod_oplus_data_record.sh ]; then
	chmod 0755 "$DR_GUARD" 2>/dev/null || true
	chcon u:object_r:vendor_file:s0 "$DR_GUARD" 2>/dev/null || true
	mount --bind "$DR_GUARD" /odm/bin/insmod_oplus_data_record.sh 2>/dev/null || true
fi

boot_companion cvchg post-fs-data
boot_companion uvctl post-fs-data

if boot_flag ART_ISA_OPT && command -v resetprop >/dev/null 2>&1; then
    resetprop dalvik.vm.isa.arm64.features "lse,crc,fp16,dotprod" || klog "ART ISA 设置失败"
fi
