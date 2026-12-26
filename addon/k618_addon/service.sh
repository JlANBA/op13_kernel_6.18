#!/system/bin/sh
# 6.18 Kernel Add-on Module v3.0
# Unified service launcher: VM/memcomp tuning + HMBird II (private edition) + cvchg + uvctl + SVOOC/PLC guard.
# Credits: palazik, walunt236, nakixii, aapplle.

MODDIR="${0%/*}"
PROP="$MODDIR/module.prop"
CTL="$MODDIR/bin/k618_ctl.sh"
LOG_FILE="$MODDIR/data/logs/k618.log"

klog() {
	mkdir -p "$MODDIR/data/logs" 2>/dev/null
	printf '[%s] %s\n' "$(date '+%m-%d %H:%M:%S' 2>/dev/null)" "$*" >> "$LOG_FILE" 2>/dev/null
}

is_zh() {
	local loc
	loc="$(getprop persist.sys.locale 2>/dev/null)"
	[ -z "$loc" ] && loc="$(getprop ro.product.locale 2>/dev/null)"
	case "$loc" in
		zh*|ZH*) return 0 ;;
		*) return 1 ;;
	esac
}

set_status() {
	local zh_tag="$1"
	local en_tag="$2"
	klog "status: $en_tag"
	[ -f "$PROP" ] || return
	if is_zh; then
		sed -i "s/^name=.*/name=6.18内核附加模块/" "$PROP"
		sed -i "s|^description=.*|description=[${zh_tag}] 为6.18提供基础配置、快充/解容与WebUI面板。鸣谢：palazik、walunt236、nakixii、aapplle。|" "$PROP"
	else
		sed -i "s/^name=.*/name=6.18 Kernel Add-on Module/" "$PROP"
		sed -i "s|^description=.*|description=[${en_tag}] Basic config, charging/battery unlock & WebUI for 6.18. Credits: palazik, walunt236, nakixii, aapplle.|" "$PROP"
	fi
}

chmod 0755 "$CTL" 2>/dev/null

# Safety guard: check kernel version BEFORE launching any daemon (auto-pause on OTA / kernel switch)
KVER="$(uname -r 2>/dev/null)"
case "$KVER" in
	6.18.*) ;;
	*)
		while [ "$(getprop sys.boot_completed 2>/dev/null)" != "1" ]; do
			sleep 2
		done
		klog "boot: auto-paused (non-6.18 kernel: $KVER); all services skipped for safe boot"
		set_status "已自动暂停：当前非6.18内核 ($KVER)，刷回6.18后自动恢复" "Auto-paused: non-6.18 kernel ($KVER), auto-resumes on 6.18"
		exit 0
		;;
esac

# Start private HMBird II tuner if bundled
HAS_PRIVATE=0
TUNER_PID=""
if [ -x "$MODDIR/bin/k618_tuner" ]; then
	HAS_PRIVATE=1
	chmod 0755 "$MODDIR/bin/k618_tuner" 2>/dev/null
	"$MODDIR/bin/k618_tuner" >/dev/null 2>&1 &
	TUNER_PID=$!
fi

while [ "$(getprop sys.boot_completed 2>/dev/null)" != "1" ]; do
	sleep 2
done

KVER="$(uname -r 2>/dev/null)"
LBR="$(cat /proc/last_boot_reason 2>/dev/null | tr '\r\n' ' ' | sed 's/[[:space:]]*$//')"
RAM_MB="$(awk '/^MemTotal:/ {printf "%d", int($2/1024); exit}' /proc/meminfo 2>/dev/null || echo 0)"
klog "boot: kver=$KVER ram=${RAM_MB}MB memcomp=$(cat /sys/kernel/mm/memcomp/compressor 2>/dev/null || echo off) bore=$(cat /proc/sys/kernel/sched_bore 2>/dev/null || echo n/a) private=$HAS_PRIVATE last_boot=${LBR:-unknown}"
case "$KVER" in
	6.18.*)
		# 1. Apply VM & memcomp tuning (saved user config or recommended defaults)
		"$CTL" apply_tuning >/dev/null 2>&1 || true
		"$CTL" thermal_apply >/dev/null 2>&1 || true
		# Re-apply after 25s so late-boot ColorOS urcc init never overwrites daily WALT sweet-spot
		(sleep 25; "$CTL" apply_tuning >/dev/null 2>&1 || true) &
		# Enable UFS SCSI LUN runtime autosuspend so idle LUNs do not keep 403MHz UFS clocks awake.
		# Keep main LUN 0:0:0:0 at 6000ms to avoid wake-up stutter after brief screen-on pauses.
		for _lun in /sys/bus/scsi/devices/0:0:0:*; do
			[ -d "$_lun/power" ] || continue
			if [ "${_lun##*/}" = "0:0:0:0" ]; then
				echo 6000 > "$_lun/power/autosuspend_delay_ms" 2>/dev/null || true
			else
				echo 1000 > "$_lun/power/autosuspend_delay_ms" 2>/dev/null || true
			fi
			echo auto > "$_lun/power/control" 2>/dev/null || true
		done
		# Boost top-app touch/gesture responsiveness (compensates when QosScheduler is inactive)
		echo 1 > /dev/cpuctl/top-app/cpu.uclamp.latency_sensitive 2>/dev/null || true
		echo 10 > /dev/cpuctl/top-app/cpu.uclamp.min 2>/dev/null || true
		# Release safe boot-time proxy votes (3 SoC rails + 4 peripheral LDOs + 5 QNOC interconnects + gcc_sun).
		# Unlocks bright-screen ~0.45-0.59W idle floor AND screen-off aosd/cxsd/ddr deep sleep.
		# Never touch gfxlvl, mxclvl, or ldob11 (use=1 proxy-only rails; releasing causes Minidump crash).
		(
			sleep 45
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
		klog "boot: applied VM/memcomp, thermal, UFS runtime-pm & safe sync_state config"

		# Helper: detect if a standalone module with the same role is already active (avoid dual-module conflicts)
		standalone_active() {
			local _id
			for _id in "$@"; do
				if [ -d "/data/adb/modules/$_id" ] && [ ! -f "/data/adb/modules/$_id/disable" ] && [ ! -f "/data/adb/modules/$_id/remove" ]; then
					echo "$_id"
					return 0
				fi
			done
			return 1
		}

		# 2. Launch cvchg constant-voltage & thermal controller (UFCS/PPS) unless disabled or standalone active
		_dup_cv="$(standalone_active cvchg op13-cvchg op13_cvchg || true)"
		if [ -n "$_dup_cv" ]; then
			klog "boot: cvchg skipped (standalone module '$_dup_cv' is active)"
		elif [ -x "$MODDIR/cvchg/bin/cvchg" ] && [ ! -f "$MODDIR/.cvchg_disabled" ]; then
			MODDIR="$MODDIR/cvchg" "$MODDIR/cvchg/bin/cvchg" service-daemon >/dev/null 2>&1 || true
			klog "boot: started cvchg daemon"
		else
			klog "boot: cvchg skipped (disabled or missing)"
		fi

		# 3. Apply uvctl battery unlock service unless disabled or standalone active
		_dup_uv="$(standalone_active uvctl uv2800 op13-battery-unlock op13_battery_unlock || true)"
		if [ -n "$_dup_uv" ]; then
			klog "boot: uvctl skipped (standalone module '$_dup_uv' is active)"
		elif [ -x "$MODDIR/uvctl/bin/uvctl" ] && [ ! -f "$MODDIR/.uvctl_disabled" ]; then
			MODDIR="$MODDIR/uvctl" "$MODDIR/uvctl/bin/uvctl" service >/dev/null 2>&1 &
			klog "boot: started uvctl service"
		else
			klog "boot: uvctl skipped (disabled or missing)"
		fi

		# 4. Launch SVOOC / PLC background thermal guard & RAM-adaptive Swap setup
		"$CTL" svooc_daemon >/dev/null 2>&1 &
		"$CTL" swap_apply >/dev/null 2>&1 &

		# 5. Re-apply VM tuning after late init settles + verify HMBird II if private edition
		if [ "$HAS_PRIVATE" -eq 1 ]; then
			if kill -0 "$TUNER_PID" 2>/dev/null; then
				HB_OK=0
				_i=0
				while [ "$_i" -lt 40 ]; do
					_i=$((_i + 1))
					HB_OUT="$(/system/bin/service check vendor.oplus.hardware.hummingbird.IOplusHmbirdService/default 2>/dev/null)"
					if (echo "$HB_OUT" | grep -q "found" && ! echo "$HB_OUT" | grep -q "not found") || \
					   ([ -d /proc/sys/hmbird_II ] && pgrep -f /system_ext/bin/oplusHmbirdBpfManager >/dev/null 2>&1); then
						HB_OK=1
						break
					fi
					# If HMBird II kernel module is loaded AND libhmbirdm.so is mounted, retry BpfManager if it exited early
					if [ -d /proc/sys/hmbird_II ] && ! pgrep -f /system_ext/bin/oplusHmbirdBpfManager >/dev/null 2>&1; then
						if [ -f /system_ext/lib64/libhmbirdm.so ] || [ -f /apex/vendor.oplus.hmbird/lib64/libhmbirdm.so ]; then
							if [ "$_i" -eq 5 ] || [ "$_i" -eq 15 ] || [ "$_i" -eq 25 ]; then
								klog "boot: retrying oplusHmbirdBpfManager (attempt $_i)"
								setprop sys.oplus.hmbird.manager.enable 1 2>/dev/null || true
							fi
						else
							setprop sys.oplus.hmbird.manager.enable 0 2>/dev/null || true
							stop oplusHmbirdBpfManager 2>/dev/null || true
							break
						fi
					fi
					sleep 3
				done
				"$CTL" apply_tuning >/dev/null 2>&1 || true
				if [ "$HB_OK" -eq 1 ]; then
					set_status "运行正常" "Running"
				else
					set_status "部分正常：基础优化与WebUI已生效，HMBird未加载(请检查元模块)" "Partial: tuning & WebUI active, HMBird not loaded (check metamodule)"
				fi
			else
				set_status "运行异常：守护进程未启动" "Error: tuner daemon not running"
			fi
		else
			sleep 15
			"$CTL" apply_tuning >/dev/null 2>&1 || true
			set_status "运行正常" "Running"
		fi
		;;
	*)
		set_status "未生效：当前非6.18内核 ($KVER)" "Inactive: not on 6.18 kernel ($KVER)"
		;;
esac
