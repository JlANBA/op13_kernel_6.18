#!/system/bin/sh
# 6.18 Kernel Add-on Unified Control Backend (k618_ctl.sh)
# Provides JSON API for KernelSU WebUI and background SVOOC/PLC thermal guard.

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
MODDIR="$(cd "$SCRIPT_DIR/.." && pwd)"
TUNING_CONF="$MODDIR/k618_tuning.conf"
SVOOC_CONF="$MODDIR/k618_svooc.conf"
THERMAL_CONF="$MODDIR/k618_thermal.conf"
SWAP_CONF="$MODDIR/k618_swap.conf"
SWAP_FILE="/data/adb/k618_swapfile"
HMBIRD_CONF="$MODDIR/k618_hmbird.conf"
HMBIRD_APPS_CONF="$MODDIR/k618_hmbird_apps.conf"
DATA_DIR="$MODDIR/data"
SESS_DIR="$DATA_DIR/sessions"
LOG_DIR="$DATA_DIR/logs"
LOG_FILE="$LOG_DIR/k618.log"
CVCHG_DIR="$MODDIR/cvchg"
UVCTL_DIR="$MODDIR/uvctl"
SVOOC_PIDFILE="$MODDIR/.svooc_daemon.pid"
WAKEUP_CONF="$MODDIR/k618_wakeup.conf"
WAKEUP_PAUSE="$MODDIR/.wakeup_pause"
WAKEUP_PAUSE_ALT="/data/adb/chaos/m15.pause"
WAKEUP_PIDFILE="$MODDIR/.wakeup_daemon.pid"
WAKEUP_STATUS_FILE="/dev/.k618_wakeup.status"
WAKEUP_PIDS_FILE="$DATA_DIR/m15_wakeup_pids"
WAKEUP_LPM_PATH="/sys/devices/system/cpu/qcom_lpm/parameters/prediction_disabled"
WAKEUP_BG_PATHS="/dev/cpuctl/background/cgroup.procs /dev/cpuctl/l-background/cgroup.procs /dev/cpuctl/restricted-background/cgroup.procs /dev/cpuctl/log/cgroup.procs"
WAKEUP_FG_PATHS="/dev/cpuctl/top-app/cgroup.procs /dev/cpuctl/foreground/cgroup.procs /dev/cpuctl/display/cgroup.procs /dev/cpuctl/touch/cgroup.procs /dev/cpuctl/camera-daemon/cgroup.procs"
WAKEUP_EXEMPT_COMMS="system_server surfaceflinger audioserver cameraserver media audio bluetooth nfc telecom phone clock alarm timer nekohasekai sing-box clash v2ray mihomo wireguard tencent.mm tencent.mobile mobileqq wechat telegram whatsapp discord slack chaos cache_ext io_prefetch adbd logd k618 cvchg uvctl hmbird"
WAKEUP_BG_TMP="$DATA_DIR/.wakeup_bg"
WAKEUP_FG_TMP="$DATA_DIR/.wakeup_fg"
WAKEUP_PIDS_TMP="$DATA_DIR/.wakeup_pids_tmp"
WAKEUP_RESTORE_TMP="$DATA_DIR/.wakeup_restore"
WAKEUP_KEEP_TMP="$DATA_DIR/.wakeup_keep"
WAKEUP_CAND_TMP="$DATA_DIR/.wakeup_cand"
WAKEUP_UPDATED_TMP="$DATA_DIR/.wakeup_updated"
WAKEUP_PROMOTE_TMP="$DATA_DIR/.wakeup_promote"

klog() {
	mkdir -p "$LOG_DIR" 2>/dev/null
	printf '[%s] %s\n' "$(date '+%m-%d %H:%M:%S' 2>/dev/null)" "$*" >> "$LOG_FILE" 2>/dev/null
	# Keep log under ~160KB
	local sz
	sz="$(wc -c < "$LOG_FILE" 2>/dev/null || echo 0)"
	if [ "${sz:-0}" -gt 163840 ]; then
		tail -n 400 "$LOG_FILE" > "$LOG_FILE.tmp" 2>/dev/null && mv -f "$LOG_FILE.tmp" "$LOG_FILE" 2>/dev/null
	fi
}

wr() {
	[ -w "$1" ] && printf '%s\n' "$2" > "$1" 2>/dev/null
}

rd() {
	# Use cat (single 4KB read syscall) instead of mksh `read < file` (which reads 1 byte at a time
	# and hits Linux sysctl.c `if (*ppos && !write) return 0;` after byte 1, truncating 50->5, 60->6).
	[ -r "$1" ] || return 0
	cat "$1" 2>/dev/null | tr -d '\r\n'
}

json_esc() {
	printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g' | tr '\n' ' '
}

system_locale() {
	local loc prop
	for prop in persist.sys.locale persist.sys.language ro.product.locale ro.product.locale.language; do
		loc="$(getprop "$prop" 2>/dev/null)"
		[ -n "$loc" ] || continue
		printf '%s' "$loc"
		return 0
	done
	printf 'en-US'
}

find_shell_back_emul() {
	local tz t
	for tz in /sys/class/thermal/thermal_zone*; do
		[ -r "$tz/type" ] || continue
		t="$(cat "$tz/type" 2>/dev/null)"
		if [ "$t" = "shell_back" ]; then
			echo "$tz/emul_temp"
			return 0
		fi
	done
	return 1
}

read_shell_temp_deci() {
	local tz t v
	for tz in /sys/class/thermal/thermal_zone*; do
		[ -r "$tz/type" ] || continue
		t="$(cat "$tz/type" 2>/dev/null)"
		if [ "$t" = "shell_back" ] && [ -r "$tz/temp" ]; then
			v="$(cat "$tz/temp" 2>/dev/null | tr -d '\r\n')"
			case "$v" in
				*[!0-9-]*) echo 0 ;;
				*)
					if [ "$v" -gt 1000 ] || [ "$v" -lt -1000 ]; then
						echo $((v / 100))
					else
						echo "$v"
					fi
					;;
			esac
			return 0
		fi
	done
	echo 0
}

vot_set() {
	local name="$1" active="$2" val="$3"
	local dir="/proc/oplus-votable/$name"
	[ -d "$dir" ] || return 1
	if [ "$active" = "1" ]; then
		wr "$dir/force_val" "$val"
		wr "$dir/force_active" "1"
	else
		wr "$dir/force_active" "0"
		wr "$dir/force_val" "0"
	fi
}

# ---- Tuning (RAM-adaptive memcomp + VM) ----
detect_memcomp_tier() {
	local mem_kb mem_mb
	mem_kb="$(awk '/^MemTotal:/ {print $2; exit}' /proc/meminfo 2>/dev/null || echo 0)"
	case "$mem_kb" in ''|*[!0-9]*) mem_kb=0 ;; esac
	mem_mb=$((mem_kb / 1024))
	if [ "$mem_mb" -le 13312 ]; then
		MC_RAM_GB=12
		MC_REC_KS=140
		MC_REC_DS=50
		MC_REC_MP=85
	elif [ "$mem_mb" -le 19456 ]; then
		MC_RAM_GB=16
		MC_REC_KS=120
		MC_REC_DS=45
		MC_REC_MP=75
	else
		MC_RAM_GB=24
		MC_REC_KS=90
		MC_REC_DS=35
		MC_REC_MP=60
	fi
}

load_tuning_defaults() {
	detect_memcomp_tier
	KSWAPD_SWAPPINESS="$MC_REC_KS"
	DIRECT_SWAPPINESS="$MC_REC_DS"
	MAX_COMP_PCT="$MC_REC_MP"
	RECOMP=0
	DEDUP=0
	WATERMARK_SCALE_FACTOR=50
	VFS_CACHE_PRESSURE=60
	DIRTY_RATIO=20
	DIRTY_BACKGROUND_RATIO=5
	COMPACTION_PROACTIVENESS=0
	WALT_OPT=1
}

load_tuning_conf() {
	load_tuning_defaults
	[ -r "$TUNING_CONF" ] && . "$TUNING_CONF" 2>/dev/null
}

save_tuning_conf() {
	cat > "$TUNING_CONF" <<EOF
KSWAPD_SWAPPINESS=$KSWAPD_SWAPPINESS
DIRECT_SWAPPINESS=$DIRECT_SWAPPINESS
MAX_COMP_PCT=$MAX_COMP_PCT
RECOMP=$RECOMP
DEDUP=$DEDUP
WATERMARK_SCALE_FACTOR=$WATERMARK_SCALE_FACTOR
VFS_CACHE_PRESSURE=$VFS_CACHE_PRESSURE
DIRTY_RATIO=$DIRTY_RATIO
DIRTY_BACKGROUND_RATIO=$DIRTY_BACKGROUND_RATIO
COMPACTION_PROACTIVENESS=$COMPACTION_PROACTIVENESS
WALT_OPT=$WALT_OPT
EOF
}

apply_tuning() {
	load_tuning_conf
	if [ -w /sys/module/memcomp/parameters/kswapd_swappiness ]; then
		wr /sys/module/memcomp/parameters/kswapd_swappiness "$KSWAPD_SWAPPINESS"
		wr /sys/module/memcomp/parameters/direct_swappiness "$DIRECT_SWAPPINESS"
		wr /sys/module/memcomp/parameters/max_stored_pct "$MAX_COMP_PCT"
	elif [ -w /sys/kernel/mm/memcomp/kswapd_swappiness ]; then
		wr /sys/kernel/mm/memcomp/kswapd_swappiness "$KSWAPD_SWAPPINESS"
		wr /sys/kernel/mm/memcomp/direct_swappiness "$DIRECT_SWAPPINESS"
		wr /sys/kernel/mm/memcomp/max_comp_pct "$MAX_COMP_PCT"
		wr /sys/kernel/mm/memcomp/recomp "$RECOMP"
		wr /sys/kernel/mm/memcomp/recomp_dict 0
		wr /sys/kernel/mm/memcomp/dedup "$DEDUP"
	else
		wr /proc/sys/vm/swappiness "$KSWAPD_SWAPPINESS"
		wr /proc/sys/vm/page-cluster 0
	fi
	wr /proc/sys/vm/watermark_scale_factor "$WATERMARK_SCALE_FACTOR"
	wr /proc/sys/vm/vfs_cache_pressure "$VFS_CACHE_PRESSURE"
	wr /proc/sys/vm/dirty_ratio "$DIRTY_RATIO"
	wr /proc/sys/vm/dirty_background_ratio "$DIRTY_BACKGROUND_RATIO"
	wr /proc/sys/vm/compaction_proactiveness "$COMPACTION_PROACTIVENESS"
	# Note: MGLRU min_ttl_ms=1000, mTHP 16kB=always, TCP BBRv3 sysctls, and VM defaults are baked into the kernel.
	# Re-assert the 3 sysctls that Android init.rc overrides after kernel boot:
	wr /sys/kernel/mm/lru_gen/enabled 3
	wr /proc/sys/kernel/printk_devkmsg "ratelimit"
	wr /proc/sys/kernel/sched_schedstats 0
	wr /proc/sys/kernel/printk "3 4 1 3"
	# Wi-Fi RX RPS: spread wlan0 softirqs across middle Oryon cores cpu2-5 (0x3c), keeping cpu0 & cpu6-7 clean
	for _r in /sys/class/net/wlan0/queues/rx-*/rps_cpus; do
		[ -w "$_r" ] && wr "$_r" "3c"
	done
	# UFS read-ahead: stock oplus_bsp_dynamic_readahead raises it to 512KB; keep 128KB
	for _q in /sys/block/sd*/queue; do
		[ -d "$_q" ] && wr "$_q/read_ahead_kb" 128
	done
	# Daily WALT governor low-power sweet-spot (pl=0 avoids 2.2GHz periodic-load inflation on video/feeds)
	if [ "${WALT_OPT:-1}" -eq 1 ]; then
		wr /sys/devices/system/cpu/cpufreq/policy0/walt/hispeed_load 90
		wr /sys/devices/system/cpu/cpufreq/policy0/walt/pl 0
		wr /sys/devices/system/cpu/cpufreq/policy0/walt/up_rate_limit_us 1000
		wr /sys/devices/system/cpu/cpufreq/policy0/walt/down_rate_limit_us 500
		wr /sys/devices/system/cpu/cpufreq/policy0/walt/rtg_boost_freq 748800
		wr /sys/devices/system/cpu/cpufreq/policy6/walt/hispeed_load 90
		wr /sys/devices/system/cpu/cpufreq/policy6/walt/pl 0
		wr /sys/devices/system/cpu/cpufreq/policy6/walt/hispeed_freq 1401600
		wr /sys/devices/system/cpu/cpufreq/policy6/walt/rtg_boost_freq 1017600
		wr /sys/devices/system/cpu/cpufreq/policy6/walt/up_rate_limit_us 2000
		wr /sys/devices/system/cpu/cpufreq/policy6/walt/down_rate_limit_us 500
		wr /proc/sys/walt/sched_conservative_pl 0
		wr /dev/cpuctl/top-app/cpu.uclamp.latency_sensitive 1
		wr /dev/cpuctl/top-app/cpu.uclamp.min 10
		wr /dev/cpuctl/display/cpu.uclamp.latency_sensitive 0
		# Trim aggressive slide/input boost tails (BORE + frame_boost_enabled=1 still guard real drops)
		wr /proc/sys/fbg/slide_boost_enabled 0
		wr /proc/sys/walt/input_boost/input_boost_ms 40
	else
		for _p in 0 6; do
			_w="/sys/devices/system/cpu/cpufreq/policy$_p/walt"
			[ -d "$_w" ] || continue
			wr "$_w/hispeed_load" 90
			wr "$_w/pl" 0
			wr "$_w/up_rate_limit_us" 0
			wr "$_w/down_rate_limit_us" 0
		done
		wr /proc/sys/walt/sched_conservative_pl 0
		wr /dev/cpuctl/top-app/cpu.uclamp.latency_sensitive 1
		wr /dev/cpuctl/top-app/cpu.uclamp.min 10
		wr /dev/cpuctl/display/cpu.uclamp.latency_sensitive 0
		wr /proc/sys/fbg/slide_boost_enabled 1
		wr /proc/sys/walt/input_boost/input_boost_ms 100
	fi
	wr /sys/kernel/tracing/tracing_on 0
}

cmd_tuning_get() {
	load_tuning_conf
	detect_memcomp_tier
	local has_mc=0
	[ -d /sys/kernel/mm/memcomp ] && has_mc=1
	local cur_ks cur_ds cur_mp cur_rc cur_dd
	if [ -r /sys/module/memcomp/parameters/kswapd_swappiness ]; then
		cur_ks="$(rd /sys/module/memcomp/parameters/kswapd_swappiness)"
		cur_ds="$(rd /sys/module/memcomp/parameters/direct_swappiness)"
		cur_mp="$(rd /sys/module/memcomp/parameters/max_stored_pct)"
		cur_rc="$RECOMP"; cur_dd="$DEDUP"
	elif [ -r /sys/kernel/mm/memcomp/kswapd_swappiness ]; then
		cur_ks="$(rd /sys/kernel/mm/memcomp/kswapd_swappiness)"
		cur_ds="$(rd /sys/kernel/mm/memcomp/direct_swappiness)"
		cur_mp="$(rd /sys/kernel/mm/memcomp/max_comp_pct)"
		cur_rc="$(rd /sys/kernel/mm/memcomp/recomp)"
		cur_dd="$(rd /sys/kernel/mm/memcomp/dedup)"
	else
		cur_ks="$(rd /proc/sys/vm/swappiness)"
		cur_ds="$DIRECT_SWAPPINESS"; cur_mp="$MAX_COMP_PCT"; cur_rc="$RECOMP"; cur_dd="$DEDUP"
	fi
	printf '{"ok":true,"has_memcomp":%d,"ram_gb":%d,"rec_ks":%d,"rec_ds":%d,"rec_mp":%d,"kswapd_swappiness":%s,"direct_swappiness":%s,"max_comp_pct":%s,"recomp":%s,"dedup":%s,"watermark_scale_factor":%s,"vfs_cache_pressure":%s,"dirty_ratio":%s,"dirty_background_ratio":%s,"compaction_proactiveness":%s,"walt_opt":%d}\n' \
		"$has_mc" "$MC_RAM_GB" "$MC_REC_KS" "$MC_REC_DS" "$MC_REC_MP" \
		"${cur_ks:-$KSWAPD_SWAPPINESS}" \
		"${cur_ds:-$DIRECT_SWAPPINESS}" \
		"${cur_mp:-$MAX_COMP_PCT}" \
		"${cur_rc:-$RECOMP}" \
		"${cur_dd:-$DEDUP}" \
		"$(rd /proc/sys/vm/watermark_scale_factor)" \
		"$(rd /proc/sys/vm/vfs_cache_pressure)" \
		"$(rd /proc/sys/vm/dirty_ratio)" \
		"$(rd /proc/sys/vm/dirty_background_ratio)" \
		"$(rd /proc/sys/vm/compaction_proactiveness)" \
		"${WALT_OPT:-1}"
}

cmd_tuning_set() {
	load_tuning_conf
	local arg k v
	for arg in "$@"; do
		k="${arg%%=*}"
		v="${arg#*=}"
		case "$v" in ''|*[!0-9]*) continue ;; esac
		case "$k" in
			kswapd_swappiness) [ "$v" -le 200 ] && KSWAPD_SWAPPINESS="$v" ;;
			direct_swappiness) [ "$v" -le 200 ] && DIRECT_SWAPPINESS="$v" ;;
			max_comp_pct) [ "$v" -ge 10 ] && [ "$v" -le 90 ] && MAX_COMP_PCT="$v" ;;
			recomp) [ "$v" -le 1 ] && RECOMP="$v" ;;
			dedup) [ "$v" -le 1 ] && DEDUP="$v" ;;
			watermark_scale_factor) [ "$v" -ge 10 ] && [ "$v" -le 500 ] && WATERMARK_SCALE_FACTOR="$v" ;;
			vfs_cache_pressure) [ "$v" -ge 10 ] && [ "$v" -le 200 ] && VFS_CACHE_PRESSURE="$v" ;;
			dirty_ratio) [ "$v" -ge 5 ] && [ "$v" -le 60 ] && DIRTY_RATIO="$v" ;;
			dirty_background_ratio) [ "$v" -ge 1 ] && [ "$v" -le 30 ] && DIRTY_BACKGROUND_RATIO="$v" ;;
			compaction_proactiveness) [ "$v" -le 100 ] && COMPACTION_PROACTIVENESS="$v" ;;
			walt_opt) [ "$v" -le 1 ] && WALT_OPT="$v" ;;
		esac
	done
	save_tuning_conf
	apply_tuning
	klog "tuning updated: ks=$KSWAPD_SWAPPINESS ds=$DIRECT_SWAPPINESS mp=$MAX_COMP_PCT wm=$WATERMARK_SCALE_FACTOR vfs=$VFS_CACHE_PRESSURE"
	cmd_tuning_get
}

cmd_tuning_reset() {
	load_tuning_defaults
	save_tuning_conf
	apply_tuning
	klog "tuning reset to defaults"
	cmd_tuning_get
}

# ---- SVOOC & PLC Bypass Control ----
load_svooc_defaults() {
	SVOOC_MAX_MA=0
	SVOOC_SHELL_EMUL_C=0
	CHG_UP_LIMIT=0
	PLC_BYPASS=0
	VOOC_DISABLE=0
}

load_svooc_conf() {
	load_svooc_defaults
	[ -r "$SVOOC_CONF" ] && . "$SVOOC_CONF" 2>/dev/null
}

save_svooc_conf() {
	cat > "$SVOOC_CONF" <<EOF
SVOOC_MAX_MA=$SVOOC_MAX_MA
SVOOC_SHELL_EMUL_C=$SVOOC_SHELL_EMUL_C
CHG_UP_LIMIT=$CHG_UP_LIMIT
PLC_BYPASS=$PLC_BYPASS
VOOC_DISABLE=$VOOC_DISABLE
EOF
}

apply_svooc_once() {
	load_svooc_conf
	local online proto batt_temp emul_path
	online="$(rd /sys/class/power_supply/usb/online)"
	[ -z "$online" ] && online=0
	proto="$(rd /sys/class/oplus_chg/common/protocol_type)"
	[ -z "$proto" ] && proto=0
	batt_temp="$(rd /sys/class/power_supply/battery/temp)"
	[ -z "$batt_temp" ] && batt_temp=250
	emul_path="$(find_shell_back_emul 2>/dev/null)"

	# VOOC protocol disable toggle
	if [ "$VOOC_DISABLE" = "1" ]; then
		vot_set VOOC_DISABLE 1 1
	else
		vot_set VOOC_DISABLE 0 0
	fi

	# Charge up limit (60..100, 0=stock/100)
	if [ -w /sys/class/oplus_chg/common/chg_up_limit ]; then
		if [ "$CHG_UP_LIMIT" -ge 60 ] && [ "$CHG_UP_LIMIT" -le 99 ]; then
			wr /sys/class/oplus_chg/common/chg_up_limit "$CHG_UP_LIMIT"
		else
			wr /sys/class/oplus_chg/common/chg_up_limit 100
		fi
	fi

	# Manual bypass charging (PLC / CHG_DISABLE)
	if [ "$PLC_BYPASS" = "1" ]; then
		[ -w /sys/class/oplus_chg/common/plc ] && wr /sys/class/oplus_chg/common/plc 1
		vot_set CHG_DISABLE 1 1
	else
		vot_set CHG_DISABLE 0 0
		[ -w /sys/class/oplus_chg/common/plc ] && wr /sys/class/oplus_chg/common/plc 0
	fi

	# SVOOC current limit & shell temp emulation (only active while online & batt_temp < 48.0C)
	if [ "$online" = "1" ] && [ "$batt_temp" -lt 480 ]; then
		if [ "$SVOOC_MAX_MA" -ge 1000 ] && [ "$SVOOC_MAX_MA" -le 11000 ]; then
			vot_set VOOC_CURR 1 "$SVOOC_MAX_MA"
		else
			vot_set VOOC_CURR 0 0
		fi
		# Shell temp injection for SVOOC (OPLUS_CHARGER_SUBTYPE: 2 = SVOOC, 1 = VOOC)
		if [ -n "$emul_path" ] && [ "$SVOOC_SHELL_EMUL_C" -ge 350 ] && [ "$SVOOC_SHELL_EMUL_C" -le 440 ]; then
			if [ "$proto" = "2" ] || [ "$proto" = "1" ]; then
				wr "$emul_path" $((SVOOC_SHELL_EMUL_C * 100))
			fi
		elif [ -n "$emul_path" ] && [ "$SVOOC_SHELL_EMUL_C" = "0" ]; then
			# Only clear if cvchg is not actively injecting (when on SVOOC or unplugged)
			if [ "$proto" = "2" ] || [ "$proto" = "1" ]; then
				wr "$emul_path" 0
			fi
		fi
	else
		vot_set VOOC_CURR 0 0
		if [ -n "$emul_path" ] && { [ "$online" != "1" ] || [ "$batt_temp" -ge 480 ]; }; then
			wr "$emul_path" 0
		fi
	fi
}

cmd_svooc_get() {
	load_svooc_conf
	printf '{"ok":true,"svooc_max_ma":%d,"svooc_shell_emul_c":%d,"chg_up_limit":%d,"plc_bypass":%d,"vooc_disable":%d}\n' \
		"$SVOOC_MAX_MA" "$SVOOC_SHELL_EMUL_C" "$CHG_UP_LIMIT" "$PLC_BYPASS" "$VOOC_DISABLE"
}

cmd_svooc_set() {
	load_svooc_conf
	local arg k v
	for arg in "$@"; do
		k="${arg%%=*}"
		v="${arg#*=}"
		case "$v" in ''|*[!0-9]*) continue ;; esac
		case "$k" in
			svooc_max_ma)
				if [ "$v" -eq 0 ] || { [ "$v" -ge 1000 ] && [ "$v" -le 11000 ]; }; then
					SVOOC_MAX_MA="$v"
				fi
				;;
			svooc_shell_emul_c)
				if [ "$v" -eq 0 ] || { [ "$v" -ge 350 ] && [ "$v" -le 440 ]; }; then
					SVOOC_SHELL_EMUL_C="$v"
				fi
				;;
			chg_up_limit)
				if [ "$v" -eq 0 ] || { [ "$v" -ge 60 ] && [ "$v" -le 100 ]; }; then
					CHG_UP_LIMIT="$v"
				fi
				;;
			plc_bypass) [ "$v" -le 1 ] && PLC_BYPASS="$v" ;;
			vooc_disable) [ "$v" -le 1 ] && VOOC_DISABLE="$v" ;;
		esac
	done
	save_svooc_conf
	apply_svooc_once
	klog "svooc/plc updated: max_ma=$SVOOC_MAX_MA shell=$SVOOC_SHELL_EMUL_C limit=$CHG_UP_LIMIT plc=$PLC_BYPASS vooc_dis=$VOOC_DISABLE"
	cmd_svooc_get
}

cmd_svooc_reset() {
	load_svooc_defaults
	save_svooc_conf
	apply_svooc_once
	klog "svooc/plc reset to defaults"
	local emul_path
	emul_path="$(find_shell_back_emul 2>/dev/null)"
	[ -n "$emul_path" ] && wr "$emul_path" 0
	cmd_svooc_get
}

record_charge_sample() {
	local sess_file="$1"
	local now soc vbat_uv ibat_ua batt_temp proto vbat_mv ibat_ma cell_mult abs_ma p_w10
	now="$(date +%s 2>/dev/null || echo 0)"
	soc="$(rd /sys/class/power_supply/battery/capacity)"
	vbat_uv="$(rd /sys/class/power_supply/battery/voltage_now)"
	ibat_ua="$(rd /sys/class/power_supply/battery/current_now)"
	batt_temp="$(rd /sys/class/power_supply/battery/temp)"
	proto="$(rd /sys/class/oplus_chg/common/protocol_type)"
	[ -z "$soc" ] && soc=0
	[ -z "$vbat_uv" ] && vbat_uv=0
	[ -z "$ibat_ua" ] && ibat_ua=0
	[ -z "$batt_temp" ] && batt_temp=0
	[ -z "$proto" ] && proto=0

	vbat_mv="$vbat_uv"
	[ "$vbat_mv" -gt 20000 ] && vbat_mv=$((vbat_mv / 1000))
	ibat_ma="$ibat_ua"
	if [ "$ibat_ma" -gt 25000 ] || [ "$ibat_ma" -lt -25000 ]; then
		ibat_ma=$((ibat_ma / 1000))
	fi
	cell_mult=2
	[ "$vbat_mv" -gt 6000 ] && cell_mult=1
	# On OP13, negative current_now = net charging into battery; positive = net discharging.
	# Only count actual net charging power into the charge curve (discharging clamps to 0.0W).
	if [ "$ibat_ma" -lt 0 ]; then
		abs_ma=$(( -ibat_ma ))
		p_w10=$(( (vbat_mv * abs_ma * cell_mult) / 100000 ))
	else
		p_w10=0
	fi
	printf '%s,%s,%s,%s,%s,%s,%s\n' "$now" "$soc" "$p_w10" "$vbat_mv" "$ibat_ma" "$batt_temp" "$proto" >> "$sess_file" 2>/dev/null
}

prune_old_sessions() {
	local cnt=0 f
	for f in $(ls -1t "$SESS_DIR"/*.csv 2>/dev/null); do
		cnt=$((cnt + 1))
		[ "$cnt" -gt 30 ] && rm -f "$f" 2>/dev/null
	done
}

cmd_svooc_daemon() {
	if [ -f "$SVOOC_PIDFILE" ]; then
		local oldpid
		oldpid="$(cat "$SVOOC_PIDFILE" 2>/dev/null)"
		if [ -n "$oldpid" ] && kill -0 "$oldpid" 2>/dev/null; then
			return 0
		fi
	fi
	echo $$ > "$SVOOC_PIDFILE"
	mkdir -p "$SESS_DIR" "$LOG_DIR" 2>/dev/null
	klog "daemon started (pid=$$)"
	local cur_sess="" last_rec=0 now vooc_released=0 th_tripped=0 th_active=0
	while true; do
		load_svooc_conf
		load_thermal_conf
		local online
		online="$(rd /sys/class/power_supply/usb/online)"
		# Thermal relax & horae disable ONLY while charging (usb/online=1) and battery < 48.0C.
		# On battery (gaming/daily), always keep stock thermal & horae running to prevent 10W+/54C runaway.
		if [ "$THERMAL_ENABLE" = "1" ] && [ "$online" = "1" ]; then
			local bt_chk
			bt_chk="$(rd /sys/class/power_supply/battery/temp)"
			if [ -n "$bt_chk" ] && [ "$bt_chk" -ge 480 ]; then
				apply_thermal_zones off
				if [ "$th_tripped" -eq 0 ] || [ "$th_active" -eq 1 ]; then
					setprop persist.sys.horae.enable 1 2>/dev/null || true
					start horae 2>/dev/null || true
					klog "safety: battery ${bt_chk} >= 48.0C, paused thermal relax (started horae)"
					th_tripped=1
					th_active=0
				fi
			elif [ "$th_tripped" -eq 0 ] || { [ -n "$bt_chk" ] && [ "$bt_chk" -le 450 ]; }; then
				if [ "$th_active" -eq 0 ]; then
					apply_thermal_zones on
					if [ "$THERMAL_DISABLE_HORAE" = "1" ]; then
						setprop persist.sys.horae.enable 0 2>/dev/null || true
						stop horae 2>/dev/null || true
					fi
					[ "$th_tripped" -eq 1 ] && klog "safety: battery cooled to ${bt_chk} <= 45.0C, resumed charging thermal relax"
					th_tripped=0
					th_active=1
				fi
			fi
		else
			if [ "$th_active" -eq 1 ] || [ "$(getprop init.svc.horae 2>/dev/null)" = "stopped" ]; then
				apply_thermal_zones off
				setprop persist.sys.horae.enable 1 2>/dev/null || true
				start horae 2>/dev/null || true
				th_active=0
			fi
			th_tripped=0
		fi
		# Guard daily WALT low-power tuning against ColorOS urcc resets
		if [ "$(rd /sys/devices/system/cpu/cpufreq/policy0/scaling_governor)" = "walt" ]; then
			load_tuning_conf
			if [ "${WALT_OPT:-1}" -eq 1 ] && [ "$(rd /sys/devices/system/cpu/cpufreq/policy0/walt/up_rate_limit_us)" = "0" ]; then
				wr /sys/devices/system/cpu/cpufreq/policy0/walt/hispeed_load 90
				wr /sys/devices/system/cpu/cpufreq/policy0/walt/pl 0
				wr /sys/devices/system/cpu/cpufreq/policy0/walt/up_rate_limit_us 1000
				wr /sys/devices/system/cpu/cpufreq/policy0/walt/down_rate_limit_us 500
				wr /sys/devices/system/cpu/cpufreq/policy0/walt/rtg_boost_freq 748800
				wr /sys/devices/system/cpu/cpufreq/policy6/walt/hispeed_load 90
				wr /sys/devices/system/cpu/cpufreq/policy6/walt/pl 0
				wr /sys/devices/system/cpu/cpufreq/policy6/walt/hispeed_freq 1401600
				wr /sys/devices/system/cpu/cpufreq/policy6/walt/rtg_boost_freq 1017600
				wr /sys/devices/system/cpu/cpufreq/policy6/walt/up_rate_limit_us 2000
				wr /sys/devices/system/cpu/cpufreq/policy6/walt/down_rate_limit_us 500
				wr /proc/sys/walt/sched_conservative_pl 0
			fi
		fi
		now="$(date +%s 2>/dev/null || echo 0)"
		if [ "$online" = "1" ]; then
			vooc_released=0
			if [ -z "$cur_sess" ]; then
				cur_sess="$SESS_DIR/$(date '+%Y%m%d_%H%M%S' 2>/dev/null).csv"
				printf '%s' "$(basename "$cur_sess" .csv)" > "$DATA_DIR/.active_session" 2>/dev/null
				record_charge_sample "$cur_sess"
				last_rec="$now"
				prune_old_sessions
				klog "charge session started: $(basename "$cur_sess")"
			elif [ $((now - last_rec)) -ge 15 ]; then
				record_charge_sample "$cur_sess"
				last_rec="$now"
			fi
		else
			if [ -n "$cur_sess" ]; then
				klog "charge session ended: $(basename "$cur_sess")"
				cur_sess=""
				rm -f "$DATA_DIR/.active_session" 2>/dev/null
			fi
		fi
		if [ "$online" = "1" ] || [ "$PLC_BYPASS" = "1" ] || [ "$VOOC_DISABLE" = "1" ] || [ "$CHG_UP_LIMIT" -gt 0 ]; then
			apply_svooc_once
			sleep 5
		else
			# Unplugged: release VOOC_CURR once and sleep 30s to minimize standby wakeups
			if [ "$vooc_released" -eq 0 ]; then
				vot_set VOOC_CURR 0 0
				vooc_released=1
			fi
			sleep 30
		fi
	done
}

# ---- M15 Wakeup Storm Suppressor & Background Timerslack Coalescer ----
load_wakeup_defaults() {
	WAKEUP_ENABLE=1
}

load_wakeup_conf() {
	load_wakeup_defaults
	[ -r "$WAKEUP_CONF" ] && . "$WAKEUP_CONF" 2>/dev/null || true
	case "$WAKEUP_ENABLE" in 0|1) ;; *) WAKEUP_ENABLE=1 ;; esac
}

save_wakeup_conf() {
	printf 'WAKEUP_ENABLE=%s\n' "$WAKEUP_ENABLE" > "$WAKEUP_CONF" 2>/dev/null || true
}

wakeup_paused() {
	[ -f "$WAKEUP_PAUSE" ] && return 0
	[ -f "$WAKEUP_PAUSE_ALT" ] && return 0
	return 1
}

wakeup_lpm_read() {
	if [ ! -r "$WAKEUP_LPM_PATH" ]; then
		printf 'na'
		return 0
	fi
	local v=""
	IFS= read -r v < "$WAKEUP_LPM_PATH" 2>/dev/null || true
	case "$v" in
		0|1) printf '%s' "$v" ;;
		*) printf 'na' ;;
	esac
}

wakeup_lpm_set() {
	local val="$1"
	[ -e "$WAKEUP_LPM_PATH" ] || return 1
	if printf '%s\n' "$val" > "$WAKEUP_LPM_PATH" 2>/dev/null; then
		W_LPM_STATE="$val"
		return 0
	fi
	return 1
}

wakeup_write_pid_slack() {
	local pid="$1" val="$2" t tid n=0
	WAKEUP_LAST_TIDS=0
	[ -d "/proc/$pid" ] || return 0
	for t in "/proc/$pid/task"/*; do
		[ -d "$t" ] || continue
		tid="${t##*/}"
		case "$tid" in ''|*[!0-9]*) continue ;; esac
		if printf '%s\n' "$val" > "/proc/$tid/timerslack_ns" 2>/dev/null; then
			n=$((n + 1))
		fi
	done
	if [ "$n" -eq 0 ]; then
		if printf '%s\n' "$val" > "/proc/$pid/timerslack_ns" 2>/dev/null; then
			n=1
		fi
	fi
	WAKEUP_LAST_TIDS="$n"
	return 0
}

wakeup_collect_pids() {
	local out="$1" list="$2" p
	{
		for p in $list; do
			[ -r "$p" ] && cat "$p" 2>/dev/null
		done
	} | awk 'NF && $1 ~ /^[0-9]+$/ && $1 > 1 {print $1}' | sort -u > "$out" 2>/dev/null
	[ -f "$out" ] || : > "$out"
}

wakeup_restore_tracked() {
	local pid slack
	W_RESTORED_PIDS="${W_RESTORED_PIDS:-0}"
	if [ -r "$WAKEUP_PIDS_FILE" ]; then
		while read -r pid slack; do
			case "$pid" in ''|*[!0-9]*) continue ;; esac
			if [ -d "/proc/$pid" ]; then
				wakeup_write_pid_slack "$pid" 50000
				W_RESTORED_PIDS=$((W_RESTORED_PIDS + 1))
			fi
		done < "$WAKEUP_PIDS_FILE"
	fi
	: > "$WAKEUP_PIDS_FILE" 2>/dev/null || true
	W_MANAGED_COUNT=0
	return 0
}

wakeup_restore_stock_standalone() {
	wakeup_restore_tracked
	wakeup_lpm_set 0 || true
	return 0
}

wakeup_write_status() {
	local enabled="$1" paused="$2" force="${3:-0}" slack_ms=0 pred="$W_LPM_STATE" line
	if [ "$enabled" = "1" ]; then
		if [ "${W_SCREEN_ON:-1}" = "1" ]; then slack_ms=25; else slack_ms=100; fi
	fi
	case "$pred" in 0|1) ;; *) pred="na" ;; esac
	line="m15=$enabled paused=$paused lpm_pred_dis=$pred screen_on=${W_SCREEN_ON:-1} game=${W_GAME:-0} busy_x100=${W_BUSY_X100:-0} bg_procs=${W_MANAGED_COUNT:-0} target_slack_ms=$slack_ms coalesced_tids=${W_COALESCED_TIDS:-0} restored_pids=${W_RESTORED_PIDS:-0}"
	if [ "$force" = "1" ] || [ "${W_LAST_STATUS_LINE:-}" != "$line" ]; then
		if printf '%s\n' "$line" > "$WAKEUP_STATUS_FILE.tmp" 2>/dev/null && mv -f "$WAKEUP_STATUS_FILE.tmp" "$WAKEUP_STATUS_FILE" 2>/dev/null; then
			W_LAST_STATUS_LINE="$line"
		fi
	fi
}

wakeup_detect_game() {
	local v=""
	W_GAME=0
	[ -r /proc/sys/hmbird_II/scx_enabled ] || return 0
	IFS= read -r v < /proc/sys/hmbird_II/scx_enabled 2>/dev/null || true
	case "$v" in
		1|1*) W_GAME=1 ;;
	esac
	return 0
}

wakeup_screen_brightness() {
	local b v found=0 valid=0 on=0
	for b in /sys/class/backlight/*/brightness; do
		[ -r "$b" ] || continue
		found=1
		v=""
		IFS= read -r v < "$b" 2>/dev/null || true
		case "$v" in ''|*[!0-9]*) continue ;; esac
		valid=1
		if [ "$v" -gt 0 ]; then on=1; fi
	done
	W_BACKLIGHT_AVAIL="$found"
	if [ "$found" -eq 1 ] && [ "$valid" -eq 1 ]; then
		W_SCREEN_ON="$on"
		return 0
	fi
	return 1
}

wakeup_detect_screen() {
	if wakeup_screen_brightness; then
		return 0
	fi
	local out
	if [ -z "${W_DUMPSYS_ON:-}" ] || [ $((W_TICK - W_DUMPSYS_TICK)) -ge 5 ]; then
		W_DUMPSYS_TICK="$W_TICK"
		W_DUMPSYS_ON=1
		if command -v dumpsys >/dev/null 2>&1; then
			out="$(dumpsys power 2>/dev/null | sed -n 's/.*Display Power: state=\([A-Z_]*\).*/\1/p' | head -n 1)"
			case "$out" in
				ON) W_DUMPSYS_ON=1 ;;
				OFF|DOZE|DOZE_SUSPEND) W_DUMPSYS_ON=0 ;;
				*)
					out="$(dumpsys display 2>/dev/null | sed -n 's/.*mScreenState=\([A-Z_]*\).*/\1/p' | head -n 1)"
					case "$out" in
						ON) W_DUMPSYS_ON=1 ;;
						OFF|DOZE|DOZE_SUSPEND) W_DUMPSYS_ON=0 ;;
					esac
					;;
			esac
		fi
	fi
	W_SCREEN_ON="$W_DUMPSYS_ON"
	return 0
}

wakeup_detect_busy() {
	local line tok total t5 t6 idle dt di busy
	local prev_total="${W_CPU_PREV_TOTAL:-0}" prev_idle="${W_CPU_PREV_IDLE:-0}"
	line=""
	IFS= read -r line < /proc/stat 2>/dev/null || true
	[ -n "$line" ] || { W_BUSY_X100=0; return 0; }
	set -- $line
	total=0
	for tok in "$@"; do
		case "$tok" in ''|*[!0-9]*) continue ;; esac
		total=$((total + tok))
	done
	t5="${5:-0}"
	t6="${6:-0}"
	case "$t5" in ''|*[!0-9]*) t5=0 ;; esac
	case "$t6" in ''|*[!0-9]*) t6=0 ;; esac
	idle=$((t5 + t6))
	[ "$total" -gt 0 ] || { W_BUSY_X100=0; return 0; }
	if [ "$prev_total" -gt 0 ] && [ "$total" -gt "$prev_total" ]; then
		dt=$((total - prev_total))
		di=$((idle - prev_idle))
		[ "$di" -lt 0 ] && di=0
		busy=$(( (dt - di) * W_NPROC * 100 / dt ))
		[ "$busy" -lt 0 ] && busy=0
		W_BUSY_X100="$busy"
	else
		W_BUSY_X100=0
	fi
	W_CPU_PREV_TOTAL="$total"
	W_CPU_PREV_IDLE="$idle"
	return 0
}

wakeup_detect_gpu() {
	local v=""
	W_GPU_BUSY=0
	[ -r /sys/class/kgsl/kgsl-3d0/gpu_busy_percentage ] || return 0
	IFS= read -r v < /sys/class/kgsl/kgsl-3d0/gpu_busy_percentage 2>/dev/null || true
	v="${v%%\%*}"
	set -- $v
	v="${1:-0}"
	case "$v" in ''|*[!0-9]*) v=0 ;; esac
	W_GPU_BUSY="$v"
	return 0
}

wakeup_read_topapp_sig() {
	local line sig=""
	if [ -r /dev/cpuctl/top-app/cgroup.procs ]; then
		while IFS= read -r line; do
			sig="$sig$line "
		done < /dev/cpuctl/top-app/cgroup.procs 2>/dev/null
	fi
	W_TOPAPP_SIG="$sig"
	return 0
}

wakeup_foreground_restore() {
	local promoted=0 pid
	[ -s "$WAKEUP_PIDS_FILE" ] || return 0
	wakeup_collect_pids "$WAKEUP_FG_TMP" "$WAKEUP_FG_PATHS"
	[ -s "$WAKEUP_FG_TMP" ] || return 0
	awk -v fg="$WAKEUP_FG_TMP" '
		BEGIN {
			while ((getline p < fg) > 0) if (p != "") infg[p] = 1
			close(fg)
		}
		($1 in infg) { print $1 }
	' "$WAKEUP_PIDS_FILE" > "$WAKEUP_PROMOTE_TMP" 2>/dev/null
	if [ -s "$WAKEUP_PROMOTE_TMP" ]; then
		while read -r pid; do
			case "$pid" in ''|*[!0-9]*) continue ;; esac
			if [ -d "/proc/$pid" ]; then
				wakeup_write_pid_slack "$pid" 50000
				W_RESTORED_PIDS=$((W_RESTORED_PIDS + 1))
			fi
			promoted=$((promoted + 1))
		done < "$WAKEUP_PROMOTE_TMP"
		if [ "$promoted" -gt 0 ]; then
			awk 'NR==FNR { rm[$1]=1; next } !($1 in rm) { print }' "$WAKEUP_PROMOTE_TMP" "$WAKEUP_PIDS_FILE" > "$WAKEUP_PIDS_TMP" 2>/dev/null && mv -f "$WAKEUP_PIDS_TMP" "$WAKEUP_PIDS_FILE"
			W_MANAGED_COUNT=$((W_MANAGED_COUNT - promoted))
			[ "$W_MANAGED_COUNT" -lt 0 ] && W_MANAGED_COUNT=0
			klog "wakeup: restored $promoted foreground PID(s) to 50us timerslack"
		fi
	fi
	return 0
}

wakeup_full_scan() {
	local target target_ms pid n
	wakeup_collect_pids "$WAKEUP_BG_TMP" "$WAKEUP_BG_PATHS"
	wakeup_collect_pids "$WAKEUP_FG_TMP" "$WAKEUP_FG_PATHS"
	[ -f "$WAKEUP_PIDS_FILE" ] || : > "$WAKEUP_PIDS_FILE"
	: > "$WAKEUP_RESTORE_TMP"
	: > "$WAKEUP_KEEP_TMP"
	awk -v fg="$WAKEUP_FG_TMP" -v bg="$WAKEUP_BG_TMP" -v rest="$WAKEUP_RESTORE_TMP" -v keep="$WAKEUP_KEEP_TMP" '
		BEGIN {
			while ((getline p < fg) > 0) if (p != "") infg[p] = 1
			close(fg)
			while ((getline p < bg) > 0) if (p != "") inbg[p] = 1
			close(bg)
		}
		{
			if ($1 in infg || !($1 in inbg))
				print $1 > rest
			else
				print $0 > keep
		}
		END { close(rest); close(keep) }
	' "$WAKEUP_PIDS_FILE" 2>/dev/null
	if [ -s "$WAKEUP_RESTORE_TMP" ]; then
		while read -r pid; do
			case "$pid" in ''|*[!0-9]*) continue ;; esac
			if [ -d "/proc/$pid" ]; then
				wakeup_write_pid_slack "$pid" 50000
				W_RESTORED_PIDS=$((W_RESTORED_PIDS + 1))
			fi
		done < "$WAKEUP_RESTORE_TMP"
	fi
	if [ "$W_SCREEN_ON" = "1" ]; then
		target=25000000
		target_ms=25
	else
		target=100000000
		target_ms=100
	fi
	: > "$WAKEUP_CAND_TMP"
	awk -v fg="$WAKEUP_FG_TMP" -v trk="$WAKEUP_KEEP_TMP" -v target="$target" -v exempt="$WAKEUP_EXEMPT_COMMS" '
		BEGIN {
			n = split(exempt, ex, " ")
			while ((getline line < trk) > 0) {
				split(line, a, " ")
				if (a[1] != "") tslack[a[1]] = a[2]
			}
			close(trk)
			while ((getline p < fg) > 0) if (p != "") infg[p] = 1
			close(fg)
		}
		{
			pid = $1
			if (pid in infg) next
			if ((pid in tslack) && tslack[pid] == target) next
			cfile = "/proc/" pid "/comm"
			comm = ""
			if ((getline comm < cfile) <= 0)
				comm = ""
			close(cfile)
			lfile = "/proc/" pid "/cmdline"
			cmdline = ""
			if ((getline cmdline < lfile) <= 0)
				cmdline = ""
			close(lfile)
			gsub(/\000/, " ", cmdline)
			c = tolower(comm " " cmdline)
			if (c == " ") next
			bad = 0
			for (i = 1; i <= n; i++)
				if (index(c, ex[i]) > 0) { bad = 1; break }
			if (bad) next
			print pid
		}
	' "$WAKEUP_BG_TMP" > "$WAKEUP_CAND_TMP" 2>/dev/null
	: > "$WAKEUP_UPDATED_TMP"
	if [ -s "$WAKEUP_CAND_TMP" ]; then
		while read -r pid; do
			case "$pid" in ''|*[!0-9]*) continue ;; esac
			printf '%s %s\n' "$pid" "$target" >> "$WAKEUP_UPDATED_TMP"
		done < "$WAKEUP_CAND_TMP"
	fi
	# Persist the tracked PID list before touching any timerslack_ns, so a crash or
	# SIGKILL can never leave an elevated PID untracked for rollback.
	awk 'NR==FNR { upd[$1]=1; next } !($1 in upd) { print }' "$WAKEUP_UPDATED_TMP" "$WAKEUP_KEEP_TMP" > "$WAKEUP_PIDS_TMP" 2>/dev/null || : > "$WAKEUP_PIDS_TMP"
	cat "$WAKEUP_UPDATED_TMP" >> "$WAKEUP_PIDS_TMP" 2>/dev/null
	mv -f "$WAKEUP_PIDS_TMP" "$WAKEUP_PIDS_FILE" 2>/dev/null || true
	W_MANAGED_COUNT="$(awk 'NF { n++ } END { print n + 0 }' "$WAKEUP_PIDS_FILE" 2>/dev/null)"
	case "$W_MANAGED_COUNT" in ''|*[!0-9]*) W_MANAGED_COUNT=0 ;; esac
	if [ -s "$WAKEUP_CAND_TMP" ]; then
		while read -r pid; do
			case "$pid" in ''|*[!0-9]*) continue ;; esac
			[ -d "/proc/$pid" ] || continue
			wakeup_write_pid_slack "$pid" "$target"
			n="$WAKEUP_LAST_TIDS"
			if [ "$n" -gt 0 ]; then
				W_COALESCED_TIDS=$((W_COALESCED_TIDS + n))
			fi
		done < "$WAKEUP_CAND_TMP"
	fi
	W_LAST_SCAN_TICK="$W_TICK"
	W_SCAN_DONE=1
	return 0
}

wakeup_daemon_cleanup() {
	[ "${W_CLEANED:-0}" = "1" ] && return 0
	W_CLEANED=1
	wakeup_restore_tracked
	wakeup_lpm_set 0 || true
	if [ -f "$WAKEUP_PIDFILE" ]; then
		local pid
		pid="$(rd "$WAKEUP_PIDFILE")"
		if [ "$pid" = "$$" ]; then
			rm -f "$WAKEUP_PIDFILE" 2>/dev/null || true
		fi
	fi
	wakeup_write_status 0 1 1
	klog "wakeup daemon stopped (pid=$$): restored prediction_disabled=0 and timerslack=50000"
	return 0
}

wakeup_stop_daemon() {
	local pid="" i=0
	if [ -f "$WAKEUP_PIDFILE" ]; then
		pid="$(rd "$WAKEUP_PIDFILE")"
	fi
	case "$pid" in ''|*[!0-9]*) pid="" ;; esac
	if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
		kill -TERM "$pid" 2>/dev/null || true
		# The daemon may be inside a 10s screen-off sleep; wait past that before giving up.
		while [ "$i" -lt 15 ] && kill -0 "$pid" 2>/dev/null; do
			i=$((i + 1))
			sleep 1
		done
	fi
	rm -f "$WAKEUP_PIDFILE" 2>/dev/null || true
}

cmd_wakeup_daemon() {
	load_wakeup_conf
	mkdir -p "$DATA_DIR" "$LOG_DIR" 2>/dev/null
	if [ -f "$WAKEUP_PIDFILE" ]; then
		local oldpid
		oldpid="$(rd "$WAKEUP_PIDFILE")"
		case "$oldpid" in
			''|*[!0-9]*) ;;
			*) kill -0 "$oldpid" 2>/dev/null && return 0 ;;
		esac
		rm -f "$WAKEUP_PIDFILE" 2>/dev/null || true
	fi
	if [ "$WAKEUP_ENABLE" != "1" ]; then
		W_RESTORED_PIDS=0
		wakeup_restore_stock_standalone
		wakeup_write_status 0 1 1
		return 0
	fi
	echo $$ > "$WAKEUP_PIDFILE" 2>/dev/null || true
	klog "wakeup daemon started (pid=$$)"
	W_TICK=0
	W_LAST_SCAN_TICK=-999
	W_LPM_LAST_CHANGE_TICK=-999
	W_WAS_PAUSED=0
	W_SCREEN_ON=1
	W_PREV_SCREEN_ON=""
	W_GAME=0
	W_BUSY_X100=0
	W_GPU_BUSY=0
	W_BACKLIGHT_AVAIL=0
	W_TOPAPP_SIG=""
	W_LAST_TOPAPP_SIG=""
	W_CPU_PREV_TOTAL=0
	W_CPU_PREV_IDLE=0
	W_DUMPSYS_ON=1
	W_DUMPSYS_TICK=-999
	W_COALESCED_TIDS=0
	W_RESTORED_PIDS=0
	W_MANAGED_COUNT=0
	W_CLEANED=0
	W_LAST_STATUS_LINE=""
	W_LPM_STATE="$(wakeup_lpm_read)"
	W_NPROC="$(ls -d /sys/devices/system/cpu/cpu[0-9]* 2>/dev/null | wc -l | tr -d ' \r\n')"
	case "$W_NPROC" in ''|*[!0-9]*) W_NPROC=1 ;; esac
	[ "$W_NPROC" -lt 1 ] && W_NPROC=1
	if [ -s "$WAKEUP_PIDS_FILE" ]; then
		wakeup_restore_tracked
	else
		: > "$WAKEUP_PIDS_FILE" 2>/dev/null || true
	fi
	rm -f "$WAKEUP_BG_TMP" "$WAKEUP_FG_TMP" "$WAKEUP_PIDS_TMP" "$WAKEUP_RESTORE_TMP" \
		"$WAKEUP_KEEP_TMP" "$WAKEUP_CAND_TMP" "$WAKEUP_UPDATED_TMP" "$WAKEUP_PROMOTE_TMP" 2>/dev/null || true
	trap 'wakeup_daemon_cleanup; exit 0' INT TERM HUP
	trap 'wakeup_daemon_cleanup' 0
	wakeup_write_status 1 0 1
	while true; do
		load_wakeup_conf
		if [ "$WAKEUP_ENABLE" != "1" ]; then
			klog "wakeup daemon exiting: disabled by config"
			break
		fi
		W_TICK=$((W_TICK + 1))
		if wakeup_paused; then
			if [ "$W_WAS_PAUSED" != "1" ]; then
				wakeup_restore_tracked
				wakeup_lpm_set 0 || true
				W_WAS_PAUSED=1
				wakeup_write_status 0 1 1
				klog "wakeup paused: restored prediction_disabled=0 and timerslack=50000"
			fi
			sleep 1
			continue
		fi
		if [ "$W_WAS_PAUSED" = "1" ]; then
			W_WAS_PAUSED=0
			W_CPU_PREV_TOTAL=0
			W_LAST_SCAN_TICK=-999
			W_PREV_SCREEN_ON=""
			W_LAST_TOPAPP_SIG=""
			klog "wakeup resumed from paused state"
		fi
		wakeup_detect_screen
		if [ "$W_SCREEN_ON" = "0" ]; then
			# Entering screen-off: write prediction_disabled=1 and apply one 100ms scan once.
			if [ "$W_PREV_SCREEN_ON" != "0" ]; then
				W_BUSY_X100=0
				W_GPU_BUSY=0
				W_CPU_PREV_TOTAL=0
				W_CPU_PREV_IDLE=0
				if [ -e "$WAKEUP_LPM_PATH" ]; then
					if wakeup_lpm_set 1; then
						W_LPM_LAST_CHANGE_TICK="$W_TICK"
					fi
				fi
				W_SCAN_DONE=0
				wakeup_full_scan
				wakeup_write_status 1 0 1
				W_PREV_SCREEN_ON="0"
			fi
			# Screen-off steady state: sleep 10s, then only builtin checks (no cgroup
			# scan, no /proc/stat read, no status write, no external command besides sleep).
			while true; do
				sleep 10
				load_wakeup_conf
				if [ "$WAKEUP_ENABLE" != "1" ]; then
					break
				fi
				if wakeup_paused; then
					break
				fi
				if [ "${W_BACKLIGHT_AVAIL:-0}" = "1" ]; then
					if wakeup_screen_brightness; then
						[ "$W_SCREEN_ON" = "1" ] && break
					fi
				else
					break
				fi
			done
			continue
		fi
		# Screen is on: detect game / CPU / GPU load with builtin reads (0 fork).
		W_TRANS_ON=0
		if [ "$W_PREV_SCREEN_ON" = "0" ]; then
			W_TRANS_ON=1
			W_LAST_SCAN_TICK=-999
		fi
		W_PREV_SCREEN_ON="1"
		wakeup_detect_game
		wakeup_detect_busy
		wakeup_detect_gpu
		# 1. Dynamic qcom_lpm prediction_disabled gate: screen-off->on first tick forces 0;
		#    game or high CPU/GPU load forces 0 immediately; calm non-game stays 1.
		if [ -e "$WAKEUP_LPM_PATH" ]; then
			if [ "$W_TRANS_ON" = "1" ]; then
				if wakeup_lpm_set 0; then
					W_LPM_LAST_CHANGE_TICK="$W_TICK"
				fi
			else
				local want=0 change_ok=0
				if [ "$W_GAME" = "0" ] && [ "$W_BUSY_X100" -lt 135 ] && [ "$W_GPU_BUSY" -lt 35 ]; then
					want=1
				else
					want=0
				fi
				if [ "$W_LPM_STATE" != "$want" ]; then
					if [ "$want" = "0" ] && { [ "$W_GAME" = "1" ] || [ "$W_BUSY_X100" -ge 135 ] || [ "$W_GPU_BUSY" -ge 35 ]; }; then
						change_ok=1
					elif [ $((W_TICK - W_LPM_LAST_CHANGE_TICK)) -ge 1 ]; then
						change_ok=1
					fi
					if [ "$change_ok" = "1" ]; then
						if wakeup_lpm_set "$want"; then
							W_LPM_LAST_CHANGE_TICK="$W_TICK"
						fi
					fi
				fi
			fi
		fi
		# 2. Screen-on: foreground comparison only when top-app cgroup changed (or scan due);
		#    full background scan runs every 10s or after wake/resume.
		W_SCAN_DONE=0
		W_SCAN_DUE=0
		if [ "$W_LAST_SCAN_TICK" -lt 0 ] || [ $((W_TICK - W_LAST_SCAN_TICK)) -ge 5 ]; then
			W_SCAN_DUE=1
		fi
		wakeup_read_topapp_sig
		if [ "$W_TOPAPP_SIG" != "$W_LAST_TOPAPP_SIG" ] && [ "$W_SCAN_DUE" = "0" ]; then
			wakeup_foreground_restore
		fi
		if [ "$W_SCAN_DUE" = "1" ]; then
			wakeup_full_scan
		fi
		W_LAST_TOPAPP_SIG="$W_TOPAPP_SIG"
		wakeup_write_status 1 0 "$W_SCAN_DONE"
		sleep 2
	done
	return 0
}

cmd_wakeup_get() {
	load_wakeup_conf
	local running=0 paused=0 pid="" lpm="na" managed=0 lpm_avail=0
	local st_m15=0 st_screen=1 st_game=0 st_busy=0 st_target=0 st_coalesced=0 st_restored=0
	if [ -f "$WAKEUP_PIDFILE" ]; then
		pid="$(rd "$WAKEUP_PIDFILE")"
		case "$pid" in
			''|*[!0-9]*) pid="" ;;
			*) [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null && running=1 ;;
		esac
	fi
	wakeup_paused && paused=1
	lpm="$(wakeup_lpm_read)"
	[ -e "$WAKEUP_LPM_PATH" ] && lpm_avail=1
	if [ -r "$WAKEUP_PIDS_FILE" ]; then
		managed="$(awk 'NF { n++ } END { print n + 0 }' "$WAKEUP_PIDS_FILE" 2>/dev/null)"
	fi
	case "$managed" in ''|*[!0-9]*) managed=0 ;; esac
	if [ -r "$WAKEUP_STATUS_FILE" ]; then
		local line kv
		line="$(cat "$WAKEUP_STATUS_FILE" 2>/dev/null)"
		for kv in $line; do
			case "$kv" in
				m15=*) st_m15="${kv#*=}" ;;
				screen_on=*) st_screen="${kv#*=}" ;;
				game=*) st_game="${kv#*=}" ;;
				busy_x100=*) st_busy="${kv#*=}" ;;
				target_slack_ms=*) st_target="${kv#*=}" ;;
				coalesced_tids=*) st_coalesced="${kv#*=}" ;;
				restored_pids=*) st_restored="${kv#*=}" ;;
			esac
		done
	fi
	case "$st_m15" in 0|1) ;; *) st_m15=0 ;; esac
	case "$st_screen" in 0|1) ;; *) st_screen=1 ;; esac
	case "$st_game" in 0|1) ;; *) st_game=0 ;; esac
	case "$st_busy" in ''|*[!0-9]*) st_busy=0 ;; esac
	case "$st_target" in ''|*[!0-9]*) st_target=0 ;; esac
	case "$st_coalesced" in ''|*[!0-9]*) st_coalesced=0 ;; esac
	case "$st_restored" in ''|*[!0-9]*) st_restored=0 ;; esac
	if [ "$WAKEUP_ENABLE" != "1" ] || [ "$paused" = "1" ] || [ "$running" != "1" ]; then
		st_m15=0
		st_target=0
	fi
	printf '{"ok":true,"enabled":%d,"running":%d,"paused":%d,"m15":%d,"screen_on":%d,"game":%d,"busy_x100":%d,"lpm_avail":%d,"lpm_pred_disabled":"%s","bg_procs":%d,"target_slack_ms":%d,"coalesced_tids":%d,"restored_pids":%d}\n' \
		"$WAKEUP_ENABLE" "$running" "$paused" "$st_m15" "$st_screen" "$st_game" "$st_busy" \
		"$lpm_avail" "$lpm" "$managed" "$st_target" "$st_coalesced" "$st_restored"
}

cmd_wakeup_set() {
	load_wakeup_conf
	local arg k v enabled="$WAKEUP_ENABLE"
	if [ $# -eq 0 ]; then
		cmd_wakeup_get
		return 0
	fi
	for arg in "$@"; do
		case "$arg" in
			enabled=*) k=enabled; v="${arg#*=}" ;;
			on|true) k=enabled; v=1 ;;
			off|false) k=enabled; v=0 ;;
			0|1) k=enabled; v="$arg" ;;
			*) continue ;;
		esac
		case "$v" in
			0) enabled=0 ;;
			1) enabled=1 ;;
		esac
	done
	WAKEUP_ENABLE="$enabled"
	save_wakeup_conf
	if [ "$WAKEUP_ENABLE" = "0" ]; then
		wakeup_stop_daemon
		W_RESTORED_PIDS=0
		wakeup_restore_stock_standalone
		wakeup_write_status 0 1 1
		klog "wakeup M15 disabled: restored prediction_disabled=0 and timerslack=50000"
	else
		rm -f "$WAKEUP_PAUSE" "$WAKEUP_PAUSE_ALT" 2>/dev/null || true
		case "$(uname -r 2>/dev/null)" in
			6.18.*) cmd_wakeup_daemon </dev/null >/dev/null 2>&1 & ;;
		esac
		klog "wakeup M15 enabled"
	fi
	cmd_wakeup_get
}

cmd_wakeup_reset() {
	wakeup_stop_daemon
	W_RESTORED_PIDS=0
	wakeup_restore_stock_standalone
	load_wakeup_defaults
	save_wakeup_conf
	rm -f "$WAKEUP_PAUSE" "$WAKEUP_PAUSE_ALT" 2>/dev/null || true
	case "$(uname -r 2>/dev/null)" in
		6.18.*) cmd_wakeup_daemon </dev/null >/dev/null 2>&1 & ;;
	esac
	klog "wakeup M15 reset to defaults (enabled=1) and restored stock state"
	cmd_wakeup_get
}

# ---- Overview JSON ----
cmd_overview() {
	local kver uptime_s sys_locale disp_ok=0 hb_mode="opensource" hb_ok=0
	kver="$(uname -r 2>/dev/null)"
	uptime_s="$(awk '{print int($1)}' /proc/uptime 2>/dev/null)"
	sys_locale="$(system_locale)"
	[ -d /sys/kernel/oplus_display ] && disp_ok=1

	if [ -x "$MODDIR/bin/k618_tuner" ]; then
		hb_mode="private"
		if [ -d /proc/sys/hmbird_II ] && pgrep -x k618_tuner >/dev/null 2>&1 && pgrep -f /system_ext/bin/oplusHmbirdBpfManager >/dev/null 2>&1; then
			hb_ok=1
		fi
	fi

	# memcomp stats
	local mc_ok=0 mc_algo="none" mc_orig=0 mc_comp=0
	if [ -d /sys/kernel/mm/memcomp ]; then
		mc_ok=1
		mc_algo="$(rd /sys/kernel/mm/memcomp/compressor)"
		[ -z "$mc_algo" ] && mc_algo="$(rd /sys/kernel/mm/memcomp/algorithm)"
		[ -z "$mc_algo" ] && mc_algo="lz4"
		if [ -r /sys/kernel/mm/memcomp/stat ]; then
			read -r mc_orig mc_comp _ < /sys/kernel/mm/memcomp/stat 2>/dev/null
		fi
	fi
	case "$mc_orig" in ''|*[!0-9]*) mc_orig=0 ;; esac
	case "$mc_comp" in ''|*[!0-9]*) mc_comp=0 ;; esac

	# battery & charging telemetry
	local soc vbat_uv ibat_ua batt_temp shell_temp usb_online proto plc_st chg_status
	soc="$(rd /sys/class/power_supply/battery/capacity)"
	vbat_uv="$(rd /sys/class/power_supply/battery/voltage_now)"
	ibat_ua="$(rd /sys/class/power_supply/battery/current_now)"
	batt_temp="$(rd /sys/class/power_supply/battery/temp)"
	usb_online="$(rd /sys/class/power_supply/usb/online)"
	proto="$(rd /sys/class/oplus_chg/common/protocol_type)"
	plc_st="$(rd /sys/class/oplus_chg/common/plc)"
	chg_status="$(rd /sys/class/power_supply/battery/status)"
	[ -z "$soc" ] && soc=0
	[ -z "$vbat_uv" ] && vbat_uv=0
	[ -z "$ibat_ua" ] && ibat_ua=0
	[ -z "$batt_temp" ] && batt_temp=0
	[ -z "$usb_online" ] && usb_online=0
	[ -z "$proto" ] && proto=0
	[ -z "$plc_st" ] && plc_st="0"

	local vbat_mv="$vbat_uv"
	[ "$vbat_mv" -gt 20000 ] && vbat_mv=$((vbat_mv / 1000))
	local vbat_max_uv vbat_min_uv vbat1_mv vbat2_mv vdiff_mv
	vbat_max_uv="$(rd /sys/class/power_supply/battery/voltage_max)"
	vbat_min_uv="$(rd /sys/class/power_supply/battery/voltage_min)"
	vbat1_mv="${vbat_max_uv:-$vbat_uv}"
	vbat2_mv="${vbat_min_uv:-$vbat_uv}"
	[ "$vbat1_mv" -gt 20000 ] && vbat1_mv=$((vbat1_mv / 1000))
	[ "$vbat2_mv" -gt 20000 ] && vbat2_mv=$((vbat2_mv / 1000))
	vdiff_mv=$((vbat1_mv - vbat2_mv))
	[ "$vdiff_mv" -lt 0 ] && vdiff_mv=$(( -vdiff_mv ))

	local vbus_uv vbus_mv
	vbus_uv="$(rd /sys/class/power_supply/usb/voltage_now)"
	vbus_mv="${vbus_uv:-0}"
	[ "$vbus_mv" -gt 20000 ] && vbus_mv=$((vbus_mv / 1000))

	local ibat_ma="$ibat_ua"
	if [ "$ibat_ma" -gt 25000 ] || [ "$ibat_ma" -lt -25000 ]; then
		ibat_ma=$((ibat_ma / 1000))
	fi
	# OnePlus 13 is 2S dual-cell; voltage_now is usually single-cell (~4200mV) or pack (~8400mV)
	local cell_mult=2
	[ "$vbat_mv" -gt 6000 ] && cell_mult=1
	local abs_ma="$ibat_ma"
	[ "$abs_ma" -lt 0 ] && abs_ma=$(( -abs_ma ))
	local power_mw=$(( (vbat_mv * abs_ma * cell_mult) / 1000 ))

	# Deep battery health & temperature telemetry (QMAX / FCC / RM / SOH / CC / BTB / hotspot)
	local batt_fcc batt_rm batt_soh batt_cc batt_type batt_manu chip_soc design_cap batt_qmax bs_soc_centi
	batt_fcc="$(rd /sys/class/oplus_chg/battery/battery_fcc)"
	batt_rm="$(rd /sys/class/oplus_chg/battery/battery_rm)"
	batt_soh="$(rd /sys/class/oplus_chg/battery/battery_soh)"
	batt_cc="$(rd /sys/class/oplus_chg/battery/battery_cc)"
	[ -z "$batt_cc" ] && batt_cc="$(rd /sys/class/power_supply/battery/cycle_count)"
	batt_type="$(rd /sys/class/oplus_chg/battery/battery_type)"
	batt_manu="$(rd /sys/class/oplus_chg/battery/battery_manu_date)"
	chip_soc="$(rd /sys/class/oplus_chg/battery/chip_soc)"
	design_cap="$(rd /sys/class/oplus_chg/battery/design_capacity)"
	batt_qmax=""
	bs_soc_centi=""
	if [ -r /sys/class/oplus_chg/battery/battery_log_head ] && [ -r /sys/class/oplus_chg/battery/battery_log_content ]; then
		local log_parsed
		log_parsed="$(awk -F',' '
			NR==1 { for(i=1;i<=NF;i++) idx[$i]=i; next }
			NF>5 {
				q = (idx["batt_qmax"] ? $(idx["batt_qmax"]) : "")
				s = (idx["bs_soc_centi"] ? $(idx["bs_soc_centi"]) : "")
				printf "%s %s", (q ? q : "0"), (s ? s : "")
				exit
			}
		' /sys/class/oplus_chg/battery/battery_log_head /sys/class/oplus_chg/battery/battery_log_content 2>/dev/null)"
		read -r batt_qmax bs_soc_centi <<EOF
$log_parsed
EOF
	fi
	[ -z "$batt_fcc" ] && batt_fcc=0
	[ -z "$batt_rm" ] && batt_rm=0
	[ -z "$batt_soh" ] && batt_soh=0
	[ -z "$batt_cc" ] && batt_cc=0
	[ -z "$chip_soc" ] && chip_soc="$soc"
	[ -z "$design_cap" ] && design_cap=0
	[ -z "$batt_qmax" ] && batt_qmax=0
	case "$batt_qmax" in ''|*[!0-9]*) batt_qmax=0 ;; esac
	# Fallback: oplus_monitor caches QMAX=0 after boot until first charger/BCC read;
	# reading bcc_parms queries ADSP directly (fields 4 & 5 = qmax_1 + qmax_2).
	if [ "$batt_qmax" -le 0 ] && [ -r /sys/class/oplus_chg/battery/bcc_parms ]; then
		local bcc_q
		bcc_q="$(awk -F',' 'NF>=5 { q = int($4) + int($5); if (q > 500 && q < 20000) print q }' /sys/class/oplus_chg/battery/bcc_parms 2>/dev/null)"
		case "$bcc_q" in ''|*[!0-9]*) ;; *) [ "$bcc_q" -gt 0 ] && batt_qmax="$bcc_q" ;; esac
	fi

	# Cached thermal zone paths (avoids scanning 80+ thermal_zone* on every overview call)
	local tz_cache="$DATA_DIR/.tz_cache"
	local TZ_SHELL="" TZ_BTB="" TZ_CPUS=""
	if [ -r "$tz_cache" ]; then
		. "$tz_cache" 2>/dev/null || true
	fi
	if [ -z "$TZ_SHELL" ] || [ -z "$TZ_CPUS" ]; then
		mkdir -p "$DATA_DIR" 2>/dev/null
		local tz tz_t
		for tz in /sys/class/thermal/thermal_zone*; do
			[ -r "$tz/type" ] && [ -r "$tz/temp" ] || continue
			IFS= read -r tz_t < "$tz/type" 2>/dev/null || continue
			case "$tz_t" in
				shell_back) TZ_SHELL="$tz/temp" ;;
				*btb*) [ -z "$TZ_BTB" ] && TZ_BTB="$tz/temp" ;;
				cpu-0-*|cpu-1-*|cpuss-*|gpuss-0) TZ_CPUS="$TZ_CPUS $tz/temp" ;;
			esac
		done
		printf 'TZ_SHELL="%s"\nTZ_BTB="%s"\nTZ_CPUS="%s"\n' "$TZ_SHELL" "$TZ_BTB" "$TZ_CPUS" > "$tz_cache" 2>/dev/null || true
	fi

	local shell_temp=0 btb_temp=0 hotspot_temp=0 tz_f tz_v tz_d
	if [ -n "$TZ_SHELL" ] && [ -r "$TZ_SHELL" ]; then
		IFS= read -r tz_v < "$TZ_SHELL" 2>/dev/null || tz_v=0
		case "$tz_v" in ''|*[!0-9-]*) tz_v=0 ;; esac
		[ "$tz_v" -gt 1000 ] && shell_temp=$((tz_v / 100)) || shell_temp="$tz_v"
	fi
	if [ -n "$TZ_BTB" ] && [ -r "$TZ_BTB" ]; then
		IFS= read -r tz_v < "$TZ_BTB" 2>/dev/null || tz_v=0
		case "$tz_v" in ''|*[!0-9-]*) tz_v=0 ;; esac
		[ "$tz_v" -gt 1000 ] && btb_temp=$((tz_v / 100)) || btb_temp="$tz_v"
	fi
	for tz_f in $TZ_CPUS; do
		[ -r "$tz_f" ] || continue
		IFS= read -r tz_v < "$tz_f" 2>/dev/null || continue
		case "$tz_v" in ''|*[!0-9-]*) continue ;; esac
		[ "$tz_v" -gt 1000 ] && tz_d=$((tz_v / 100)) || tz_d="$tz_v"
		[ "$tz_d" -gt "$hotspot_temp" ] && hotspot_temp="$tz_d"
	done

	local shutdown_mv=0
	if [ -r /proc/oplus-votable/GAUGE_SHUTDOWN_VOLTAGE/status ]; then
		shutdown_mv="$(awk -F'v=' '/effective=/{split($2,a,/[ \r\n]/); print a[1]; exit}' /proc/oplus-votable/GAUGE_SHUTDOWN_VOLTAGE/status 2>/dev/null)"
	fi
	case "$shutdown_mv" in ''|*[!0-9]*) shutdown_mv=0 ;; esac

	local cvchg_running=0 cvchg_ko=0 uvctl_ko=0
	pgrep -f "$CVCHG_DIR/bin/cvchg" >/dev/null 2>&1 && cvchg_running=1
	[ -d /sys/module/cvchg ] && cvchg_ko=1
	[ -d /sys/module/uvctl ] && uvctl_ko=1

	printf '{"ok":true,"kver":"%s","locale":"%s","uptime_s":%s,"display_ok":%d,"hmbird_mode":"%s","hmbird_ok":%d,"memcomp":{"ok":%d,"algo":"%s","orig_bytes":%s,"comp_bytes":%s},"battery":{"soc":%s,"chip_soc":%s,"real_soc_str":"%s","vbat_mv":%s,"vbat1_mv":%s,"vbat2_mv":%s,"vdiff_mv":%s,"vbus_mv":%s,"ibat_ma":%s,"power_mw":%s,"batt_temp_deci":%s,"shell_temp_deci":%s,"btb_temp_deci":%s,"hotspot_temp_deci":%s,"usb_online":%s,"proto":%s,"plc":"%s","status":"%s","qmax":%s,"fcc":%s,"rm":%s,"soh":%s,"cc":%s,"design_cap":%s,"shutdown_mv":%s,"type":"%s","manu_date":"%s"},"services":{"cvchg_running":%d,"cvchg_ko":%d,"uvctl_ko":%d}}\n' \
		"$(json_esc "$kver")" "$(json_esc "$sys_locale")" "${uptime_s:-0}" "$disp_ok" "$hb_mode" "$hb_ok" \
		"$mc_ok" "$(json_esc "$mc_algo")" "$mc_orig" "$mc_comp" \
		"$soc" "$chip_soc" "$(json_esc "$bs_soc_centi")" "$vbat_mv" "$vbat1_mv" "$vbat2_mv" "$vdiff_mv" "$vbus_mv" "$ibat_ma" "$power_mw" "$batt_temp" "$shell_temp" "$btb_temp" "$hotspot_temp" "$usb_online" "$proto" "$(json_esc "$plc_st")" "$(json_esc "$chg_status")" \
		"$batt_qmax" "$batt_fcc" "$batt_rm" "$batt_soh" "$batt_cc" "$design_cap" "$shutdown_mv" "$(json_esc "$batt_type")" "$(json_esc "$batt_manu")" \
		"$cvchg_running" "$cvchg_ko" "$uvctl_ko"
}

# ---- Thermal Relax (Safe Extreme-GT-style thermal easing, never masks usb-therm or batt-therm) ----
load_thermal_defaults() {
	THERMAL_ENABLE=0
	THERMAL_DISABLE_HORAE=1
	THERMAL_GAUGE_FAST=1
	THERMAL_SHELL_MC=33000
	THERMAL_BOARD_MC=29500
}

load_thermal_conf() {
	load_thermal_defaults
	[ -f "$THERMAL_CONF" ] && . "$THERMAL_CONF" 2>/dev/null
}

save_thermal_conf() {
	cat > "$THERMAL_CONF" <<EOF
THERMAL_ENABLE=$THERMAL_ENABLE
THERMAL_DISABLE_HORAE=$THERMAL_DISABLE_HORAE
THERMAL_GAUGE_FAST=$THERMAL_GAUGE_FAST
THERMAL_SHELL_MC=$THERMAL_SHELL_MC
THERMAL_BOARD_MC=$THERMAL_BOARD_MC
EOF
}

apply_thermal_zones() {
	local mode="$1" tz t val
	for tz in /sys/class/thermal/thermal_zone*; do
		[ -r "$tz/type" ] && [ -w "$tz/emul_temp" ] || continue
		t="$(cat "$tz/type" 2>/dev/null)"
		case "$t" in
			# SAFETY: Never mask usb-therm or batt-therm to preserve port & battery hardware protection
			pm8550_gpio03_usr|pm8550vs_g_tz|pm8550b_tz|pm8550vs_c_tz|pa-therm2-sys3|rear-tof-therm|cam-flash-therm|wlan-therm|xo-therm|oplus_thermal_ipa|board_temp|ap_ntc|ltepa_ntc|nrpa_ntc|wcn_temp)
				if [ "$mode" = "on" ]; then
					wr "$tz/emul_temp" "$THERMAL_BOARD_MC"
				else
					wr "$tz/emul_temp" 0
				fi
				;;
			shell*)
				if [ "$mode" = "on" ]; then
					wr "$tz/emul_temp" "$THERMAL_SHELL_MC"
				else
					wr "$tz/emul_temp" 0
				fi
				;;
		esac
	done
	if [ -w /proc/shell-temp ]; then
		local i
		for i in 0 1 2 3 4 5 6 7 8 9; do
			if [ "$mode" = "on" ]; then
				printf '%d %d\n' "$i" "$THERMAL_BOARD_MC" > /proc/shell-temp 2>/dev/null || true
			else
				printf '%d 0\n' "$i" > /proc/shell-temp 2>/dev/null || true
			fi
		done
	fi
}

cmd_thermal_apply() {
	load_thermal_conf
	local batt_temp online
	batt_temp="$(rd /sys/class/power_supply/battery/temp)"
	online="$(rd /sys/class/power_supply/usb/online)"
	[ -z "$batt_temp" ] && batt_temp=250

	if [ "$THERMAL_ENABLE" = "1" ] && [ "$online" = "1" ] && [ "$batt_temp" -lt 480 ]; then
		apply_thermal_zones on
		if [ "$THERMAL_DISABLE_HORAE" = "1" ]; then
			setprop persist.sys.horae.enable 0 2>/dev/null || true
			stop horae 2>/dev/null || true
		else
			setprop persist.sys.horae.enable 1 2>/dev/null || true
			start horae 2>/dev/null || true
		fi
		if [ "$THERMAL_GAUGE_FAST" = "1" ] && [ -d /proc/oplus-votable/GAUGE_UPDATE ]; then
			wr /proc/oplus-votable/GAUGE_UPDATE/force_val 1000
			wr /proc/oplus-votable/GAUGE_UPDATE/force_active 1
		elif [ -d /proc/oplus-votable/GAUGE_UPDATE ]; then
			wr /proc/oplus-votable/GAUGE_UPDATE/force_active 0
		fi
	else
		apply_thermal_zones off
		# Always restore and start horae when unplugged, disabled, or paused by safety threshold
		setprop persist.sys.horae.enable 1 2>/dev/null || true
		start horae 2>/dev/null || true
		[ -d /proc/oplus-votable/GAUGE_UPDATE ] && wr /proc/oplus-votable/GAUGE_UPDATE/force_active 0
	fi
}

cmd_thermal_get() {
	load_thermal_conf
	printf '{"ok":true,"enabled":%d,"disable_horae":%d,"gauge_fast":%d,"shell_mc":%d,"board_mc":%d}\n' \
		"$THERMAL_ENABLE" "$THERMAL_DISABLE_HORAE" "$THERMAL_GAUGE_FAST" "$THERMAL_SHELL_MC" "$THERMAL_BOARD_MC"
}

cmd_thermal_set() {
	load_thermal_conf
	local arg k v
	for arg in "$@"; do
		k="${arg%%=*}"
		v="${arg#*=}"
		case "$v" in ''|*[!0-9]*) continue ;; esac
		case "$k" in
			enabled) [ "$v" -le 1 ] && THERMAL_ENABLE="$v" ;;
			disable_horae) [ "$v" -le 1 ] && THERMAL_DISABLE_HORAE="$v" ;;
			gauge_fast) [ "$v" -le 1 ] && THERMAL_GAUGE_FAST="$v" ;;
			shell_mc) [ "$v" -ge 25000 ] && [ "$v" -le 42000 ] && THERMAL_SHELL_MC="$v" ;;
			board_mc) [ "$v" -ge 25000 ] && [ "$v" -le 42000 ] && THERMAL_BOARD_MC="$v" ;;
		esac
	done
	save_thermal_conf
	cmd_thermal_apply
	klog "thermal relax updated: enable=$THERMAL_ENABLE horae_off=$THERMAL_DISABLE_HORAE gauge_fast=$THERMAL_GAUGE_FAST"
	cmd_thermal_get
}

cmd_thermal_reset() {
	load_thermal_defaults
	save_thermal_conf
	cmd_thermal_apply
	klog "thermal relax reset to stock"
	cmd_thermal_get
}

# ---- RAM-Adaptive Disk Swap (OnePlus 13: 12GB->8GB, 16GB->8GB, 24GB->6GB) ----
detect_ram_tier() {
	local mem_kb mem_mb
	mem_kb="$(awk '/^MemTotal:/ {print $2; exit}' /proc/meminfo 2>/dev/null || echo 0)"
	case "$mem_kb" in ''|*[!0-9]*) mem_kb=0 ;; esac
	mem_mb=$((mem_kb / 1024))
	if [ "$mem_mb" -le 13312 ]; then
		RAM_TIER_GB=12
		REC_SWAP_MB=8192
		REC_SWAPPINESS=60
	elif [ "$mem_mb" -le 19456 ]; then
		RAM_TIER_GB=16
		REC_SWAP_MB=8192
		REC_SWAPPINESS=50
	else
		RAM_TIER_GB=24
		REC_SWAP_MB=6144
		REC_SWAPPINESS=30
	fi
}

load_swap_defaults() {
	SWAP_ENABLE=0
	SWAP_SIZE_MB=0
	SWAP_SWAPPINESS=0
}

load_swap_conf() {
	load_swap_defaults
	[ -r "$SWAP_CONF" ] && . "$SWAP_CONF" 2>/dev/null || true
	case "$SWAP_ENABLE" in 0|1) ;; *) SWAP_ENABLE=1 ;; esac
	case "$SWAP_SIZE_MB" in ''|*[!0-9]*) SWAP_SIZE_MB=0 ;; esac
	case "$SWAP_SWAPPINESS" in ''|*[!0-9]*) SWAP_SWAPPINESS=0 ;; esac
}

save_swap_conf() {
	cat > "$SWAP_CONF" <<EOF
SWAP_ENABLE=$SWAP_ENABLE
SWAP_SIZE_MB=$SWAP_SIZE_MB
SWAP_SWAPPINESS=$SWAP_SWAPPINESS
EOF
}

swap_busybox() {
	if [ -x /data/adb/ksu/bin/busybox ]; then
		echo "/data/adb/ksu/bin/busybox"
	else
		echo ""
	fi
}

swap_run() {
	local cmd="$1"
	shift
	local bb
	bb="$(swap_busybox)"
	if [ -n "$bb" ]; then
		"$bb" "$cmd" "$@"
	else
		"$cmd" "$@"
	fi
}

swap_detach_ours() {
	local lp=""
	[ -r "$DATA_DIR/.swap_loop" ] && lp="$(cat "$DATA_DIR/.swap_loop" 2>/dev/null | tr -d '\r\n')"
	if [ -n "$lp" ]; then
		swap_run swapoff "$lp" >/dev/null 2>&1 || swapoff "$lp" >/dev/null 2>&1 || true
		swap_run losetup -d "$lp" >/dev/null 2>&1 || losetup -d "$lp" >/dev/null 2>&1 || true
		rm -f "$DATA_DIR/.swap_loop"
	fi
	if grep -q "$SWAP_FILE" /proc/swaps 2>/dev/null; then
		swap_run swapoff "$SWAP_FILE" >/dev/null 2>&1 || swapoff "$SWAP_FILE" >/dev/null 2>&1 || true
	fi
	# Also clean any stale loop device still backing SWAP_FILE
	local stale
	for stale in $(swap_run losetup -a 2>/dev/null | grep "$SWAP_FILE" | cut -d: -f1); do
		swap_run swapoff "$stale" >/dev/null 2>&1 || true
		swap_run losetup -d "$stale" >/dev/null 2>&1 || true
	done
}

cmd_swap_off() {
	swap_detach_ours
	rm -f "$SWAP_FILE" 2>/dev/null || true
	klog "swap disabled and swapfile removed"
}

cmd_swap_apply() {
	mkdir -p "$DATA_DIR" 2>/dev/null
	local lockdir="$DATA_DIR/.swap.lock"
	if ! mkdir "$lockdir" 2>/dev/null; then
		return 0
	fi
	load_swap_conf
	detect_ram_tier

	# Safety guard: CONFIG_MEMCOMP=y hooks mm/swapfile.c (swap_memcomp_transport);
	# mounting a loop-backed disk swapfile alongside memcomp causes SIGBUS on swap-in (init panic).
	if [ -d /sys/kernel/mm/memcomp ]; then
		swap_detach_ours
		rm -f "$SWAP_FILE" 2>/dev/null || true
		rmdir "$lockdir" 2>/dev/null || true
		return 0
	fi

	local eff_mb="$SWAP_SIZE_MB"
	[ "$eff_mb" -le 0 ] && eff_mb="$REC_SWAP_MB"
	local eff_sw="$SWAP_SWAPPINESS"
	[ "$eff_sw" -le 0 ] && eff_sw="$REC_SWAPPINESS"

	if [ "$SWAP_ENABLE" != "1" ]; then
		swap_detach_ours
		rm -f "$SWAP_FILE" 2>/dev/null || true
		rmdir "$lockdir" 2>/dev/null || true
		return 0
	fi

	# Check if our swap is already active with the exact requested size (compare in MB to avoid 32-bit mksh overflow >2GB)
	local cur_lp="" cur_mb=0
	[ -r "$DATA_DIR/.swap_loop" ] && cur_lp="$(cat "$DATA_DIR/.swap_loop" 2>/dev/null | tr -d '\r\n')"
	if [ -f "$SWAP_FILE" ]; then
		cur_mb="$(stat -c%s "$SWAP_FILE" 2>/dev/null | awk '{printf "%d", int($1 / 1048576)}')"
		case "$cur_mb" in ''|*[!0-9]*) cur_mb=0 ;; esac
	fi
	if [ -n "$cur_lp" ] && grep -q "^${cur_lp}[[:space:]]" /proc/swaps 2>/dev/null && [ "$cur_mb" -eq "$eff_mb" ]; then
		wr /proc/sys/vm/swappiness "$eff_sw"
		wr /proc/sys/vm/page-cluster 0
		rmdir "$lockdir" 2>/dev/null || true
		return 0
	fi

	swap_detach_ours

	# Verify /data has enough free space (target + 4GB safety margin, in KB)
	local avail_kb existing_kb need_kb
	avail_kb="$(df -k /data 2>/dev/null | awk 'NR==2 {print $4}')"
	case "$avail_kb" in ''|*[!0-9]*) avail_kb=0 ;; esac
	existing_kb=$((cur_mb * 1024))
	need_kb=$(( (eff_mb + 4096) * 1024 ))
	if [ $((avail_kb + existing_kb)) -lt "$need_kb" ]; then
		klog "swap skipped: insufficient /data free space (avail=${avail_kb}KB need=${need_kb}KB)"
		rmdir "$lockdir" 2>/dev/null || true
		return 1
	fi

	if [ "$cur_mb" -ne "$eff_mb" ]; then
		rm -f "$SWAP_FILE" 2>/dev/null || true
		if command -v fallocate >/dev/null 2>&1; then
			fallocate -l "${eff_mb}M" "$SWAP_FILE" 2>/dev/null || swap_run dd if=/dev/zero of="$SWAP_FILE" bs=1M count="$eff_mb" 2>/dev/null
		else
			swap_run dd if=/dev/zero of="$SWAP_FILE" bs=1M count="$eff_mb" 2>/dev/null
		fi
		chmod 0600 "$SWAP_FILE" 2>/dev/null || true
	fi

	if [ ! -f "$SWAP_FILE" ]; then
		klog "swap error: failed to create $SWAP_FILE"
		rmdir "$lockdir" 2>/dev/null || true
		return 1
	fi

	# Attach via loop device (reliable on Android f2fs with inline encryption)
	local lp=""
	lp="$(swap_run losetup -f 2>/dev/null | tr -d '\r\n')"
	if [ -n "$lp" ] && swap_run losetup "$lp" "$SWAP_FILE" >/dev/null 2>&1; then
		if swap_run mkswap "$lp" >/dev/null 2>&1 && (swap_run swapon -p 10 "$lp" >/dev/null 2>&1 || swap_run swapon "$lp" >/dev/null 2>&1); then
			printf '%s\n' "$lp" > "$DATA_DIR/.swap_loop"
			wr /proc/sys/vm/swappiness "$eff_sw"
			wr /proc/sys/vm/page-cluster 0
			klog "swap enabled: ${eff_mb}MB (tier=${RAM_TIER_GB}GB, swappiness=${eff_sw}, dev=${lp})"
			rmdir "$lockdir" 2>/dev/null || true
			return 0
		fi
		swap_run losetup -d "$lp" >/dev/null 2>&1 || true
	fi

	# Fallback: direct file swapon
	if swap_run mkswap "$SWAP_FILE" >/dev/null 2>&1 && (swap_run swapon -p 10 "$SWAP_FILE" >/dev/null 2>&1 || swap_run swapon "$SWAP_FILE" >/dev/null 2>&1); then
		wr /proc/sys/vm/swappiness "$eff_sw"
		wr /proc/sys/vm/page-cluster 0
		klog "swap enabled: ${eff_mb}MB (tier=${RAM_TIER_GB}GB, swappiness=${eff_sw}, dev=file)"
		rmdir "$lockdir" 2>/dev/null || true
		return 0
	fi

	klog "swap error: swapon failed on $SWAP_FILE"
	rmdir "$lockdir" 2>/dev/null || true
	return 1
}

cmd_swap_get() {
	load_swap_conf
	detect_ram_tier

	# Safety guard: CONFIG_MEMCOMP=y hooks mm/swapfile.c (swap_memcomp_transport);
	# mounting a loop-backed disk swapfile alongside memcomp causes SIGBUS on swap-in (init panic).
	if [ -d /sys/kernel/mm/memcomp ]; then
		swap_detach_ours
		rm -f "$SWAP_FILE" 2>/dev/null || true
		rmdir "$lockdir" 2>/dev/null || true
		return 0
	fi
	local eff_mb="$SWAP_SIZE_MB" eff_sw="$SWAP_SWAPPINESS"
	[ "$eff_mb" -le 0 ] && eff_mb="$REC_SWAP_MB"
	[ "$eff_sw" -le 0 ] && eff_sw="$REC_SWAPPINESS"

	local active=0 total_kb=0 used_kb=0 dev=""
	local lp=""
	[ -r "$DATA_DIR/.swap_loop" ] && lp="$(cat "$DATA_DIR/.swap_loop" 2>/dev/null | tr -d '\r\n')"
	if [ -r /proc/swaps ]; then
		local line
		line="$(awk -v lp="$lp" -v sf="$SWAP_FILE" '
			NR>1 {
				if ((lp != "" && $1 == lp) || $1 == sf) {
					printf "%s %d %d", $1, $3, $4; exit
				}
			}
		' /proc/swaps 2>/dev/null)"
		if [ -n "$line" ]; then
			active=1
			read -r dev total_kb used_kb <<EOF
$line
EOF
		fi
	fi
	local mc_block=0
	[ -d /sys/kernel/mm/memcomp ] && mc_block=1
	printf '{"ok":true,"enabled":%d,"size_mb":%d,"eff_size_mb":%d,"rec_size_mb":%d,"swappiness":%d,"eff_swappiness":%d,"rec_swappiness":%d,"ram_gb":%d,"active":%d,"total_kb":%d,"used_kb":%d,"dev":"%s","memcomp_conflict":%d}\n' \
		"$SWAP_ENABLE" "$SWAP_SIZE_MB" "$eff_mb" "$REC_SWAP_MB" \
		"$SWAP_SWAPPINESS" "$eff_sw" "$REC_SWAPPINESS" "$RAM_TIER_GB" \
		"$active" "${total_kb:-0}" "${used_kb:-0}" "$(json_esc "$dev")" "$mc_block"
}

cmd_swap_set() {
	load_swap_conf
	local arg k v
	for arg in "$@"; do
		k="${arg%%=*}"
		v="${arg#*=}"
		case "$v" in ''|*[!0-9]*) continue ;; esac
		case "$k" in
			enabled) [ "$v" -le 1 ] && SWAP_ENABLE="$v" ;;
			size_mb) [ "$v" -le 16384 ] && SWAP_SIZE_MB="$v" ;;
			swappiness) [ "$v" -le 100 ] && SWAP_SWAPPINESS="$v" ;;
		esac
	done
	save_swap_conf
	cmd_swap_apply >/dev/null 2>&1 || true
	cmd_swap_get
}

cmd_swap_reset() {
	load_swap_defaults
	save_swap_conf
	cmd_swap_apply >/dev/null 2>&1 || true
	klog "swap reset to RAM-adaptive defaults"
	cmd_swap_get
}

# ---- Charge Session History & Logs API ----
cmd_chg_sessions() {
	mkdir -p "$SESS_DIR" 2>/dev/null
	local active_id=""
	[ -r "$DATA_DIR/.active_session" ] && active_id="$(cat "$DATA_DIR/.active_session" 2>/dev/null | tr -d '\r\n')"
	printf '{"ok":true,"active_id":"%s","sessions":[' "$(json_esc "$active_id")"
	local first=1 f id stats
	for f in $(ls -1t "$SESS_DIR"/*.csv 2>/dev/null); do
		[ -s "$f" ] || continue
		id="$(basename "$f" .csv)"
		stats="$(awk -F',' '
			NF>=6 {
				if (n==0) { t0=$1; s0=$2 }
				t1=$1; s1=$2; p=$3+0
				if (p > maxp) maxp=p
				sump += p; n++
			}
			END {
				if (n==0) exit 1
				printf "%d,%d,%d,%d,%d,%d,%d", t0, t1, s0, s1, maxp, int(sump/n), n
			}
		' "$f" 2>/dev/null)" || continue
		local t0 t1 s0 s1 maxp avgp cnt is_act=0
		IFS=',' read -r t0 t1 s0 s1 maxp avgp cnt <<EOF
$stats
EOF
		[ "$id" = "$active_id" ] && is_act=1
		[ "$first" -eq 0 ] && printf ','
		first=0
		printf '{"id":"%s","start_ts":%d,"end_ts":%d,"start_soc":%d,"end_soc":%d,"max_w10":%d,"avg_w10":%d,"count":%d,"active":%d}' \
			"$(json_esc "$id")" "$t0" "$t1" "$s0" "$s1" "$maxp" "$avgp" "$cnt" "$is_act"
	done
	printf ']}\n'
}

cmd_chg_session_data() {
	mkdir -p "$SESS_DIR" 2>/dev/null
	local req="$1" active_id="" target="" is_live=0
	[ -r "$DATA_DIR/.active_session" ] && active_id="$(cat "$DATA_DIR/.active_session" 2>/dev/null | tr -d '\r\n')"
	if [ -z "$req" ] || [ "$req" = "live" ]; then
		if [ -n "$active_id" ] && [ -s "$SESS_DIR/$active_id.csv" ]; then
			target="$SESS_DIR/$active_id.csv"
			req="$active_id"
			is_live=1
		else
			# Fallback to latest recorded session if unplugged
			target="$(ls -1t "$SESS_DIR"/*.csv 2>/dev/null | head -n 1)"
			[ -n "$target" ] && req="$(basename "$target" .csv)"
		fi
	else
		# Sanitize session id (only digits and underscore)
		case "$req" in
			*[!0-9_]*) echo '{"ok":false,"error":"invalid id"}'; return 1 ;;
		esac
		[ -s "$SESS_DIR/$req.csv" ] && target="$SESS_DIR/$req.csv"
		[ "$req" = "$active_id" ] && is_live=1
	fi

	local online soc fcc rm ibat_ua ibat_ma eta_min=-1
	online="$(rd /sys/class/power_supply/usb/online)"
	soc="$(rd /sys/class/power_supply/battery/capacity)"
	fcc="$(rd /sys/class/oplus_chg/battery/battery_fcc)"
	rm="$(rd /sys/class/oplus_chg/battery/battery_rm)"
	ibat_ua="$(rd /sys/class/power_supply/battery/current_now)"
	[ -z "$online" ] && online=0
	[ -z "$soc" ] && soc=0
	[ -z "$fcc" ] && fcc=5800
	[ -z "$rm" ] && rm=$((fcc * soc / 100))
	[ -z "$ibat_ua" ] && ibat_ua=0
	ibat_ma="$ibat_ua"
	if [ "$ibat_ma" -gt 25000 ] || [ "$ibat_ma" -lt -25000 ]; then
		ibat_ma=$((ibat_ma / 1000))
	fi
	if [ "$online" = "1" ] && [ "$soc" -lt 100 ]; then
		# Only estimate ETA when net charging into battery (ibat_ma < -150 mA)
		if [ "$ibat_ma" -lt -150 ]; then
			local chg_ma rem_mah
			chg_ma=$(( -ibat_ma ))
			rem_mah=$((fcc - rm))
			[ "$rem_mah" -lt 0 ] && rem_mah=0
			if [ "$soc" -lt 85 ]; then
				eta_min=$(( (rem_mah * 60 * 115) / (chg_ma * 100) ))
			else
				eta_min=$(( (rem_mah * 60) / chg_ma ))
			fi
			[ "$eta_min" -lt 1 ] && eta_min=1
		elif [ "$ibat_ma" -ge 0 ]; then
			eta_min=-2
		fi
	elif [ "$online" = "1" ] && [ "$soc" -ge 100 ]; then
		eta_min=0
	fi

	if [ -z "$target" ] || [ ! -s "$target" ]; then
		printf '{"ok":true,"id":"","is_live":%d,"online":%d,"eta_min":%d,"elapsed_min":0,"start_soc":%d,"end_soc":%d,"max_w10":0,"avg_w10":0,"points":[]}\n' \
			"$is_live" "$online" "$eta_min" "$soc" "$soc"
		return 0
	fi

	# Downsample to at most 48 bars in awk and emit complete JSON
	awk -F',' -v id="$req" -v live="$is_live" -v online="$online" -v eta="$eta_min" '
		NF>=6 {
			n++
			ts[n]=$1+0; s[n]=$2+0; p[n]=$3+0; v[n]=$4+0; i[n]=$5+0; bt[n]=$6+0
			if (p[n] > maxp) maxp=p[n]
			sump += p[n]
		}
		END {
			if (n==0) {
				printf "{\"ok\":true,\"id\":\"%s\",\"is_live\":%d,\"online\":%d,\"eta_min\":%d,\"elapsed_min\":0,\"start_soc\":0,\"end_soc\":0,\"max_w10\":0,\"avg_w10\":0,\"points\":[]}\n", id, live, online, eta
				exit
			}
			elap = int((ts[n] - ts[1]) / 60)
			if (elap < 0) elap = 0
			avgp = int(sump / n)
			printf "{\"ok\":true,\"id\":\"%s\",\"is_live\":%d,\"online\":%d,\"eta_min\":%d,\"elapsed_min\":%d,\"start_soc\":%d,\"end_soc\":%d,\"max_w10\":%d,\"avg_w10\":%d,\"points\":[", id, live, online, eta, elap, s[1], s[n], maxp, avgp
			maxbars = 48
			if (n <= maxbars) {
				for (k=1; k<=n; k++) {
					if (k>1) printf ","
					printf "[%d,%d,%d,%d]", ts[k], s[k], p[k], bt[k]
				}
			} else {
				for (b=0; b<maxbars; b++) {
					k = int((b * (n - 1)) / (maxbars - 1)) + 1
					if (b>0) printf ","
					printf "[%d,%d,%d,%d]", ts[k], s[k], p[k], bt[k]
				}
			}
			printf "]}\n"
		}
	' "$target" 2>/dev/null
}

cmd_chg_sessions_clear() {
	local active_id="" f id
	[ -r "$DATA_DIR/.active_session" ] && active_id="$(cat "$DATA_DIR/.active_session" 2>/dev/null | tr -d '\r\n')"
	for f in "$SESS_DIR"/*.csv; do
		[ -f "$f" ] || continue
		id="$(basename "$f" .csv)"
		[ "$id" = "$active_id" ] && continue
		rm -f "$f" 2>/dev/null
	done
	klog "charge history cleared by user"
	echo '{"ok":true}'
}

cmd_chg_session_export() {
	local req="$1" active_id="" target=""
	[ -r "$DATA_DIR/.active_session" ] && active_id="$(cat "$DATA_DIR/.active_session" 2>/dev/null | tr -d '\r\n')"
	if [ -z "$req" ] || [ "$req" = "live" ]; then
		if [ -n "$active_id" ] && [ -s "$SESS_DIR/$active_id.csv" ]; then
			target="$SESS_DIR/$active_id.csv"
			req="$active_id"
		else
			target="$(ls -1t "$SESS_DIR"/*.csv 2>/dev/null | head -n 1)"
			[ -n "$target" ] && req="$(basename "$target" .csv)"
		fi
	else
		case "$req" in
			*[!0-9_]*) echo '{"ok":false,"error":"invalid id"}'; return 1 ;;
		esac
		[ -s "$SESS_DIR/$req.csv" ] && target="$SESS_DIR/$req.csv"
	fi
	if [ -z "$target" ] || [ ! -s "$target" ]; then
		echo '{"ok":false,"error":"no session data"}'
		return 1
	fi
	mkdir -p /sdcard/Download 2>/dev/null || true
	local out="/sdcard/Download/k618_charge_${req}.csv"
	{
		echo "timestamp,time,soc_pct,power_w,vbat_mv,ibat_ma,batt_temp_c,protocol_id"
		awk -F',' 'NF>=6 {
			cmd = "date -d @" $1 " +\"%Y-%m-%d %H:%M:%S\" 2>/dev/null"
			cmd | getline tstr
			close(cmd)
			if (tstr == "") tstr = $1
			printf "%s,%s,%s,%.1f,%s,%s,%.1f,%s\n", $1, tstr, $2, ($3+0)/10, $4, $5, ($6+0)/10, ($7 ? $7 : 0)
		}' "$target"
	} > "$out" 2>/dev/null || { echo '{"ok":false,"error":"write failed"}'; return 1; }
	klog "exported charge session to $out"
	printf '{"ok":true,"path":"%s"}\n' "$(json_esc "$out")"
}

cmd_logs_export() {
	mkdir -p /sdcard/Download 2>/dev/null || true
	local out="/sdcard/Download/k618_log_$(date '+%Y%m%d_%H%M%S' 2>/dev/null).txt"
	if [ -r "$LOG_FILE" ]; then
		cp -f "$LOG_FILE" "$out" 2>/dev/null || { echo '{"ok":false,"error":"write failed"}'; return 1; }
	else
		echo "(empty)" > "$out" 2>/dev/null
	fi
	printf '{"ok":true,"path":"%s"}\n' "$(json_esc "$out")"
}

cmd_hmbird_get() {
	local avail=0 mode="auto"
	[ -x "$MODDIR/bin/k618_tuner" ] && avail=1
	if [ -r "$HMBIRD_CONF" ]; then
		local m
		m="$(sed -n 's/^MODE=//p' "$HMBIRD_CONF" 2>/dev/null | tr -d '\r\n')"
		case "$m" in auto|daily|light|balanced|heavy|extreme) mode="$m" ;; esac
	fi
	printf '{"ok":true,"avail":%d,"mode":"%s"}\n' "$avail" "$mode"
}

cmd_hmbird_set() {
	local mode="$1"
	case "$mode" in
		auto|daily|light|balanced|heavy|extreme) ;;
		*) mode="auto" ;;
	esac
	printf 'MODE=%s\n' "$mode" > "$HMBIRD_CONF" 2>/dev/null
	klog "hmbird profile set to $mode"
	cmd_hmbird_get
}

cmd_hmbird_apps_list() {
	# Single-pass awk over pm list + dumpsys game + /data/app game-engine libs (<120ms total!)
	local tmp_games="$DATA_DIR/.games_tmp"
	mkdir -p "$DATA_DIR" 2>/dev/null
	{
		dumpsys game 2>/dev/null | awk '/package /{for(i=1;i<=NF;i++) if($i=="package" && $(i+1)!="") print $(i+1)}'
		local d lib p
		for d in /data/app/*/*/lib/arm64 /data/app/*/*/lib/arm; do
			[ -d "$d" ] || continue
			for lib in "$d"/libunity.so "$d"/libil2cpp.so "$d"/libUE4.so "$d"/libUnreal.so "$d"/libcocos*.so "$d"/libgodot*.so "$d"/libfmod*.so "$d"/libhl.so; do
				if [ -e "$lib" ]; then
					p="${d#/data/app/*/}"
					echo "${p%%-*}"
					break
				fi
			done
		done
	} | sort -u > "$tmp_games" 2>/dev/null || : > "$tmp_games"
	[ -f "$HMBIRD_APPS_CONF" ] || : > "$HMBIRD_APPS_CONF"
	pm list packages -3 2>/dev/null | sed 's/^package://' | awk -v gfile="$tmp_games" -v cfile="$HMBIRD_APPS_CONF" '
		BEGIN {
			while ((getline g < gfile) > 0) { if (g != "") isg[g] = 1 }
			close(gfile)
			while ((getline line < cfile) > 0) {
				n = split(line, a, "=")
				if (n >= 2 && a[1] != "") { ov[a[1]] = a[2]; seen_c[a[1]] = 1 }
			}
			close(cfile)
			printf "{\"ok\":true,\"apps\":["
			first = 1
		}
		function emit(pkg,   tier, def_t, gflag) {
			if (pkg == "" || emitted[pkg]) return
			emitted[pkg] = 1
			tier = (pkg in ov) ? ov[pkg] : "auto"
			gflag = 0
			if (pkg ~ /(kurogame\.kjq|mihoyo\.hyperion|mihoyo\.hoyolab|miyoushe|hypergryph\.skland|tencent\.mobileqq|tencent\.mm|tencent\.tim|tencent\.gamehelper|nearme\.gamecenter|ss\.android\.ugc|smile\.gifmaker|taobao|jingdong|alipay|weibo)/) {
				def_t = "off"
			} else if (pkg ~ /(endfield|yuanshen|Genshin|wutheringwaves|mingchao|hkrpg|StarRail|\.nap|Zenless|infinitynikki|nshm|arknights|bh3|honkai|naraka|jujutsu|silverpalace|yh\.laohu|carx|grid|wreckfest)/) {
				def_t = "heavy"
				gflag = 1
			} else if (pkg ~ /(tmgp\.sgame|pubgmhd|deltaforce|dfm|codm|lolm|jkchess|\.cf$|cfm|mf\.uam|valorant|mobile\.legends|brawlstars|speedmobile|qqspeed|popkart|aceforce|Phigros)/) {
				def_t = "balanced"
				gflag = 1
			} else if (pkg in isg) {
				def_t = "light"
				gflag = 1
			} else {
				def_t = "off"
			}
			if (!first) printf ","
			first = 0
			printf "{\"pkg\":\"%s\",\"tier\":\"%s\",\"def\":\"%s\",\"is_game\":%d}", pkg, tier, def_t, gflag
		}
		{ emit($1) }
		END {
			for (p in seen_c) emit(p)
			printf "]}\n"
		}
	'
	rm -f "$tmp_games" 2>/dev/null || true
}

cmd_hmbird_app_set() {
	local pkg="$1" tier="$2"
	case "$pkg" in
		''|*[!A-Za-z0-9._-]*) echo '{"ok":false,"error":"invalid pkg"}'; return 1 ;;
	esac
	case "$tier" in
		auto|daily|light|balanced|heavy|extreme|off) ;;
		*) echo '{"ok":false,"error":"invalid tier"}'; return 1 ;;
	esac
	touch "$HMBIRD_APPS_CONF" 2>/dev/null
	awk -F'=' -v p="$pkg" '$1!=p && NF>=2' "$HMBIRD_APPS_CONF" > "$HMBIRD_APPS_CONF.tmp" 2>/dev/null || true
	if [ "$tier" != "auto" ]; then
		printf '%s=%s\n' "$pkg" "$tier" >> "$HMBIRD_APPS_CONF.tmp"
	fi
	mv -f "$HMBIRD_APPS_CONF.tmp" "$HMBIRD_APPS_CONF" 2>/dev/null
	klog "hmbird app rule: $pkg=$tier"
	printf '{"ok":true,"pkg":"%s","tier":"%s"}\n' "$(json_esc "$pkg")" "$tier"
}

cmd_hmbird_apps_reset() {
	rm -f "$HMBIRD_APPS_CONF" 2>/dev/null
	klog "hmbird per-app rules cleared"
	echo '{"ok":true}'
}

cmd_logs_get() {
	mkdir -p "$LOG_DIR" 2>/dev/null
	local text=""
	if [ -r "$LOG_FILE" ]; then
		text="$(tail -n 120 "$LOG_FILE" 2>/dev/null | sed 's/\\/\\\\/g; s/"/\\"/g' | awk '{printf "%s\\n", $0}')"
	fi
	printf '{"ok":true,"path":"%s","log":"%s"}\n' "$(json_esc "$LOG_FILE")" "$text"
}

cmd_logs_clear() {
	mkdir -p "$LOG_DIR" 2>/dev/null
	: > "$LOG_FILE" 2>/dev/null
	klog "log cleared by user"
	echo '{"ok":true}'
}

CMD="$1"
shift 2>/dev/null || true

case "$CMD" in
	overview) cmd_overview ;;
	tuning_get) cmd_tuning_get ;;
	tuning_set) cmd_tuning_set "$@" ;;
	tuning_reset) cmd_tuning_reset ;;
	apply_tuning) apply_tuning ;;
	thermal_get) cmd_thermal_get ;;
	thermal_set) cmd_thermal_set "$@" ;;
	thermal_apply) cmd_thermal_apply ;;
	thermal_reset) cmd_thermal_reset ;;
	swap_get) cmd_swap_get ;;
	swap_set) cmd_swap_set "$@" ;;
	swap_apply) cmd_swap_apply ;;
	swap_reset) cmd_swap_reset ;;
	swap_off) cmd_swap_off ;;
	hmbird_get) cmd_hmbird_get ;;
	hmbird_set) cmd_hmbird_set "$@" ;;
	hmbird_apps_list) cmd_hmbird_apps_list ;;
	hmbird_app_set) cmd_hmbird_app_set "$@" ;;
	hmbird_apps_reset) cmd_hmbird_apps_reset ;;
	chg_sessions) cmd_chg_sessions ;;
	chg_session_data) cmd_chg_session_data "$@" ;;
	chg_sessions_clear) cmd_chg_sessions_clear ;;
	chg_session_export) cmd_chg_session_export "$@" ;;
	logs_get) cmd_logs_get ;;
	logs_clear) cmd_logs_clear ;;
	logs_export) cmd_logs_export ;;
	svooc_get) cmd_svooc_get ;;
	svooc_set) cmd_svooc_set "$@" ;;
	svooc_reset) cmd_svooc_reset ;;
	svooc_daemon) cmd_svooc_daemon ;;
	wakeup_get) cmd_wakeup_get ;;
	wakeup_set) cmd_wakeup_set "$@" ;;
	wakeup_reset) cmd_wakeup_reset ;;
	wakeup_daemon) cmd_wakeup_daemon ;;
	cvchg_toggle)
		[ -x "$CVCHG_DIR/bin/cvchg" ] || { echo '{"ok":false,"error":"cvchg binary missing"}'; exit 1; }
		if [ "$1" = "0" ]; then
			touch "$MODDIR/.cvchg_disabled"
			MODDIR="$CVCHG_DIR" "$CVCHG_DIR/bin/cvchg" webui clear_forces >/dev/null 2>&1 || true
			pkill -f "[c]vchg/bin/cvchg" >/dev/null 2>&1 || true
			klog "cvchg disabled by user (restored to stock)"
			echo '{"ok":true,"enabled":0}'
		else
			rm -f "$MODDIR/.cvchg_disabled"
			MODDIR="$CVCHG_DIR" "$CVCHG_DIR/bin/cvchg" service-daemon >/dev/null 2>&1 || true
			klog "cvchg enabled by user"
			echo '{"ok":true,"enabled":1}'
		fi
		;;
	cvchg_enabled)
		if [ -f "$MODDIR/.cvchg_disabled" ]; then
			echo '{"ok":true,"enabled":0}'
		else
			echo '{"ok":true,"enabled":1}'
		fi
		;;
	cvchg)
		[ -x "$CVCHG_DIR/bin/cvchg" ] || { echo '{"ok":false,"error":"cvchg binary missing"}'; exit 1; }
		MODDIR="$CVCHG_DIR" exec "$CVCHG_DIR/bin/cvchg" webui "$@"
		;;
	uvctl)
		[ -x "$UVCTL_DIR/bin/uvctl" ] || { echo '{"ok":false,"error":"uvctl binary missing"}'; exit 1; }
		case "$1" in
			save) rm -f "$MODDIR/.uvctl_disabled"; klog "uvctl saved: $*" ;;
			restore) touch "$MODDIR/.uvctl_disabled"; klog "uvctl restored to stock" ;;
		esac
		MODDIR="$UVCTL_DIR" exec "$UVCTL_DIR/bin/uvctl" webui "$@"
		;;
	*)
		echo '{"ok":false,"error":"unknown command"}'
		exit 1
		;;
esac
