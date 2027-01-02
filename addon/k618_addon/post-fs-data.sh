#!/system/bin/sh
MODDIR="${0%/*}"

# Safety guard: auto-pause all early hooks/guards on non-6.18 kernels (e.g., after OTA back to stock 6.6)
KVER="$(uname -r 2>/dev/null)"
case "$KVER" in
	6.18.*|7.3.*)
		rm -f "$MODDIR/skip_mount" 2>/dev/null || true
		# Fallback bind-mount for HMBird II files if metamodule skipped mounting on kernel switch
		if [ -f "$MODDIR/system/system_ext/lib64/libhmbirdm.so" ]; then
			_hb_bind() {
				local src="$1" dst="$2" ctx="$3"
				[ -f "$src" ] && [ -f "$dst" ] || return 0
				if ! grep -q " $dst " /proc/mounts 2>/dev/null; then
					chmod 0644 "$src" 2>/dev/null || true
					chcon "$ctx" "$src" 2>/dev/null || true
					mount --bind "$src" "$dst" 2>/dev/null || true
				fi
			}
			_hb_bind "$MODDIR/system/system_ext/lib64/libhmbirdm.so" /system_ext/lib64/libhmbirdm.so u:object_r:system_lib_file:s0
			_hb_bind "$MODDIR/system/system_ext/etc/sys_hummingbird_scene_config.xml" /system_ext/etc/sys_hummingbird_scene_config.xml u:object_r:system_file:s0
			_hb_bind "$MODDIR/system/odm/etc/hmbird/sys_hummingbird_scene_config.xml" /odm/etc/hmbird/sys_hummingbird_scene_config.xml u:object_r:vendor_configs_file:s0
			_hb_bind "$MODDIR/system/vendor/etc/hmbird/sys_hummingbird_scene_config.xml" /vendor/etc/hmbird/sys_hummingbird_scene_config.xml u:object_r:vendor_configs_file:s0
		fi
		;;
	*)
		# Prevent 6.18/7.3 system/ overlays (e.g., HMBird II libhmbirdm.so) from breaking stock 6.6 SCX
		touch "$MODDIR/skip_mount" 2>/dev/null || true
		for _p in \
			/system_ext/lib64/libhmbirdm.so \
			/system_ext/etc/sys_hummingbird_scene_config.xml \
			/odm/etc/hmbird/sys_hummingbird_scene_config.xml \
			/vendor/etc/hmbird/sys_hummingbird_scene_config.xml; do
			umount -l "$_p" 2>/dev/null || true
		done
		mkdir -p "$MODDIR/data/logs" 2>/dev/null
		printf '[%s] post-fs-data: auto-paused + skip_mount set (non-6.18/7.3 kernel: %s)\n' "$(date '+%m-%d %H:%M:%S' 2>/dev/null)" "$KVER" >> "$MODDIR/data/logs/k618.log" 2>/dev/null
		exit 0
		;;
esac

# Protect 6.18 kernel modules from ColorOS scripts attempting to rmmod or insmod stock 6.6 .ko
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

if [ -x "$MODDIR/cvchg/bin/cvchg" ]; then
	MODDIR="$MODDIR/cvchg" "$MODDIR/cvchg/bin/cvchg" post-fs-data >/dev/null 2>&1 || true
fi
if [ -x "$MODDIR/uvctl/bin/uvctl" ]; then
	MODDIR="$MODDIR/uvctl" "$MODDIR/uvctl/bin/uvctl" post-fs-data >/dev/null 2>&1 || true
fi

# Ensure ART dex2oat explicitly enables Oryon ARMv8.2+ ISA extensions
if command -v resetprop >/dev/null 2>&1; then
	resetprop dalvik.vm.isa.arm64.features "lse,crc,fp16,dotprod" 2>/dev/null || true
fi
