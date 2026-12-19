#!/system/bin/sh
# 6.18 Kernel Add-on Unified Control Backend (k618_ctl.sh)
# Provides JSON API for KernelSU WebUI and background SVOOC/PLC thermal guard.

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
MODDIR="$(cd "$SCRIPT_DIR/.." && pwd)"
TUNING_CONF="$MODDIR/k618_tuning.conf"
SVOOC_CONF="$MODDIR/k618_svooc.conf"
CVCHG_DIR="$MODDIR/cvchg"
UVCTL_DIR="$MODDIR/uvctl"
SVOOC_PIDFILE="$MODDIR/.svooc_daemon.pid"

wr() {
	[ -w "$1" ] && printf '%s' "$2" > "$1" 2>/dev/null
}

rd() {
	[ -r "$1" ] && cat "$1" 2>/dev/null | tr -d '\r\n'
}

json_esc() {
	printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g' | tr '\n' ' '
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

# ---- Tuning (memcomp + VM) ----
load_tuning_defaults() {
	KSWAPD_SWAPPINESS=80
	DIRECT_SWAPPINESS=40
	MAX_COMP_PCT=55
	RECOMP=0
	DEDUP=0
	WATERMARK_SCALE_FACTOR=50
	VFS_CACHE_PRESSURE=60
	DIRTY_RATIO=20
	DIRTY_BACKGROUND_RATIO=5
	COMPACTION_PROACTIVENESS=0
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
EOF
}

apply_tuning() {
	load_tuning_conf
	if [ -w /sys/kernel/mm/memcomp/kswapd_swappiness ]; then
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
	wr /proc/sys/vm/dirty_expire_centisecs 1500
	wr /proc/sys/vm/dirty_writeback_centisecs 500
	wr /proc/sys/vm/compaction_proactiveness "$COMPACTION_PROACTIVENESS"
}

cmd_tuning_get() {
	load_tuning_conf
	local has_mc=0
	[ -d /sys/kernel/mm/memcomp ] && has_mc=1
	local cur_ks cur_ds cur_mp cur_rc cur_dd
	if [ -r /sys/kernel/mm/memcomp/kswapd_swappiness ]; then
		cur_ks="$(rd /sys/kernel/mm/memcomp/kswapd_swappiness)"
		cur_ds="$(rd /sys/kernel/mm/memcomp/direct_swappiness)"
		cur_mp="$(rd /sys/kernel/mm/memcomp/max_comp_pct)"
		cur_rc="$(rd /sys/kernel/mm/memcomp/recomp)"
		cur_dd="$(rd /sys/kernel/mm/memcomp/dedup)"
	else
		cur_ks="$(rd /proc/sys/vm/swappiness)"
		cur_ds="$DIRECT_SWAPPINESS"; cur_mp="$MAX_COMP_PCT"; cur_rc="$RECOMP"; cur_dd="$DEDUP"
	fi
	printf '{"ok":true,"has_memcomp":%d,"kswapd_swappiness":%s,"direct_swappiness":%s,"max_comp_pct":%s,"recomp":%s,"dedup":%s,"watermark_scale_factor":%s,"vfs_cache_pressure":%s,"dirty_ratio":%s,"dirty_background_ratio":%s,"compaction_proactiveness":%s}\n' \
		"$has_mc" \
		"${cur_ks:-$KSWAPD_SWAPPINESS}" \
		"${cur_ds:-$DIRECT_SWAPPINESS}" \
		"${cur_mp:-$MAX_COMP_PCT}" \
		"${cur_rc:-$RECOMP}" \
		"${cur_dd:-$DEDUP}" \
		"$(rd /proc/sys/vm/watermark_scale_factor)" \
		"$(rd /proc/sys/vm/vfs_cache_pressure)" \
		"$(rd /proc/sys/vm/dirty_ratio)" \
		"$(rd /proc/sys/vm/dirty_background_ratio)" \
		"$(rd /proc/sys/vm/compaction_proactiveness)"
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
		esac
	done
	save_tuning_conf
	apply_tuning
	cmd_tuning_get
}

cmd_tuning_reset() {
	load_tuning_defaults
	save_tuning_conf
	apply_tuning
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
	cmd_svooc_get
}

cmd_svooc_reset() {
	load_svooc_defaults
	save_svooc_conf
	apply_svooc_once
	local emul_path
	emul_path="$(find_shell_back_emul 2>/dev/null)"
	[ -n "$emul_path" ] && wr "$emul_path" 0
	cmd_svooc_get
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
	while true; do
		load_svooc_conf
		local online
		online="$(rd /sys/class/power_supply/usb/online)"
		if [ "$online" = "1" ] || [ "$PLC_BYPASS" = "1" ] || [ "$VOOC_DISABLE" = "1" ] || [ "$CHG_UP_LIMIT" -gt 0 ]; then
			apply_svooc_once
			sleep 3
		else
			# Unplugged: make sure VOOC_CURR is released and sleep longer
			vot_set VOOC_CURR 0 0
			sleep 10
		fi
	done
}

# ---- Overview JSON ----
cmd_overview() {
	local kver uptime_s disp_ok=0 hb_mode="opensource" hb_ok=0
	kver="$(uname -r 2>/dev/null)"
	uptime_s="$(awk '{print int($1)}' /proc/uptime 2>/dev/null)"
	[ -d /sys/kernel/oplus_display ] && disp_ok=1

	if [ -x "$MODDIR/bin/k618_tuner" ]; then
		hb_mode="private"
		local hb_out
		hb_out="$(/system/bin/service check vendor.oplus.hardware.hummingbird.IOplusHmbirdService/default 2>/dev/null)"
		if echo "$hb_out" | grep -q "found" && ! echo "$hb_out" | grep -q "not found"; then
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
	shell_temp="$(read_shell_temp_deci)"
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

	# BTB temp & CPU hotspot temp (deci-C)
	local btb_temp=0 hotspot_temp=0 tz tz_t tz_v tz_d
	for tz in /sys/class/thermal/thermal_zone*; do
		[ -r "$tz/type" ] && [ -r "$tz/temp" ] || continue
		tz_t="$(cat "$tz/type" 2>/dev/null)"
		case "$tz_t" in
			*btb*)
				tz_v="$(cat "$tz/temp" 2>/dev/null | tr -d '\r\n')"
				case "$tz_v" in ''|*[!0-9-]*) continue ;; esac
				[ "$tz_v" -gt 1000 ] && tz_d=$((tz_v / 100)) || tz_d="$tz_v"
				[ "$tz_d" -gt "$btb_temp" ] && btb_temp="$tz_d"
				;;
			cpu-*|cpuss-*)
				tz_v="$(cat "$tz/temp" 2>/dev/null | tr -d '\r\n')"
				case "$tz_v" in ''|*[!0-9-]*) continue ;; esac
				[ "$tz_v" -gt 1000 ] && tz_d=$((tz_v / 100)) || tz_d="$tz_v"
				[ "$tz_d" -gt "$hotspot_temp" ] && hotspot_temp="$tz_d"
				;;
		esac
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

	printf '{"ok":true,"kver":"%s","uptime_s":%s,"display_ok":%d,"hmbird_mode":"%s","hmbird_ok":%d,"memcomp":{"ok":%d,"algo":"%s","orig_bytes":%s,"comp_bytes":%s},"battery":{"soc":%s,"chip_soc":%s,"real_soc_str":"%s","vbat_mv":%s,"vbat1_mv":%s,"vbat2_mv":%s,"vdiff_mv":%s,"vbus_mv":%s,"ibat_ma":%s,"power_mw":%s,"batt_temp_deci":%s,"shell_temp_deci":%s,"btb_temp_deci":%s,"hotspot_temp_deci":%s,"usb_online":%s,"proto":%s,"plc":"%s","status":"%s","qmax":%s,"fcc":%s,"rm":%s,"soh":%s,"cc":%s,"design_cap":%s,"shutdown_mv":%s,"type":"%s","manu_date":"%s"},"services":{"cvchg_running":%d,"cvchg_ko":%d,"uvctl_ko":%d}}\n' \
		"$(json_esc "$kver")" "${uptime_s:-0}" "$disp_ok" "$hb_mode" "$hb_ok" \
		"$mc_ok" "$(json_esc "$mc_algo")" "$mc_orig" "$mc_comp" \
		"$soc" "$chip_soc" "$(json_esc "$bs_soc_centi")" "$vbat_mv" "$vbat1_mv" "$vbat2_mv" "$vdiff_mv" "$vbus_mv" "$ibat_ma" "$power_mw" "$batt_temp" "$shell_temp" "$btb_temp" "$hotspot_temp" "$usb_online" "$proto" "$(json_esc "$plc_st")" "$(json_esc "$chg_status")" \
		"$batt_qmax" "$batt_fcc" "$batt_rm" "$batt_soh" "$batt_cc" "$design_cap" "$shutdown_mv" "$(json_esc "$batt_type")" "$(json_esc "$batt_manu")" \
		"$cvchg_running" "$cvchg_ko" "$uvctl_ko"
}

CMD="$1"
shift 2>/dev/null || true

case "$CMD" in
	overview) cmd_overview ;;
	tuning_get) cmd_tuning_get ;;
	tuning_set) cmd_tuning_set "$@" ;;
	tuning_reset) cmd_tuning_reset ;;
	apply_tuning) apply_tuning ;;
	svooc_get) cmd_svooc_get ;;
	svooc_set) cmd_svooc_set "$@" ;;
	svooc_reset) cmd_svooc_reset ;;
	svooc_daemon) cmd_svooc_daemon ;;
	cvchg)
		[ -x "$CVCHG_DIR/bin/cvchg" ] || { echo '{"ok":false,"error":"cvchg binary missing"}'; exit 1; }
		MODDIR="$CVCHG_DIR" exec "$CVCHG_DIR/bin/cvchg" webui "$@"
		;;
	uvctl)
		[ -x "$UVCTL_DIR/bin/uvctl" ] || { echo '{"ok":false,"error":"uvctl binary missing"}'; exit 1; }
		MODDIR="$UVCTL_DIR" exec "$UVCTL_DIR/bin/uvctl" webui "$@"
		;;
	*)
		echo '{"ok":false,"error":"unknown command"}'
		exit 1
		;;
esac
