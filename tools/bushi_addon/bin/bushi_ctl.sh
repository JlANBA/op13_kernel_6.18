#!/system/bin/sh
# 7.3 Kernel Add-on Unified Control Backend (bushi_ctl.sh)
# Provides JSON API for KernelSU WebUI and background SVOOC/PLC thermal guard.

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
MODDIR="$(cd "$SCRIPT_DIR/.." && pwd)"
. "$SCRIPT_DIR/common.sh" || exit 1
SVOOC_CONF="$MODDIR/bushi_svooc.conf"
THERMAL_CONF="$MODDIR/bushi_thermal.conf"
MEMCOMP_CONF="$MODDIR/bushi_memcomp.conf"
DATA_DIR="$MODDIR/data"
SESS_DIR="$DATA_DIR/sessions"
CVCHG_DIR="$MODDIR/cvchg"
WALT_STATE="$DATA_DIR/.walt_state"
WALT_RESTORE_INFO="$DATA_DIR/.walt_last_restore"
WALT_LOCK_DIR="$DATA_DIR/.walt_lock"
WALT_LOCK_FILE="$DATA_DIR/.walt.lock"
WALT_LOCK_MODE=""
WALT_LOCK_OWNER=""
CURR_UNIT_CACHE="$DATA_DIR/.curr_unit"
SVOOC_DAEMON_CLEANED=0

# Migrated files are data, never shell programs.
read_settings() {
	local file="$1" key value
	shift
	[ -r "$file" ] || return 0
	while IFS='=' read -r key value; do
		case "$value" in ''|*[!0-9]*|0?*) continue ;; esac
		case " $* " in *" $key "*) export "$key=$value" ;; esac
	done < "$file"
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

is_uint() {
	case "$1" in ''|*[!0-9]*) return 1 ;; *) return 0 ;; esac
}

is_signed_int() {
	case "$1" in
		''|'-') return 1 ;;
		-*) case "${1#-}" in ''|*[!0-9]*) return 1 ;; esac ;;
		*)  case "$1" in *[!0-9]*) return 1 ;; esac ;;
	esac
	return 0
}

json_uint_or_null() {
	if is_uint "$1"; then
		printf '%s' "$1"
	else
		printf 'null'
	fi
}

json_int_or_null() {
	if is_signed_int "$1"; then
		printf '%s' "$1"
	else
		printf 'null'
	fi
}

sys_boot_id() {
	local bid
	bid="$(rd /proc/sys/kernel/random/boot_id)"
	if [ -n "$bid" ]; then
		printf '%s' "$bid"
		return 0
	fi
	bid="$(awk '/^btime / {print $2; exit}' /proc/stat 2>/dev/null)"
	printf '%s' "${bid:-unknown}"
}

# Read Linux /sys/class/thermal/thermal_zone*/temp (millidegrees C per kernel ABI) -> deci-C (0.1 C).
# Rejects disabled zones, unreadable/non-numeric reads, known error sentinels, and out-of-range values.
tz_read_deci() {
	local path="$1" min_mc="$2" max_mc="$3" rej_zero="${4:-1}"
	local dir mode raw
	[ -n "$path" ] && [ -r "$path" ] || return 1
	dir="${path%/temp}"
	if [ -r "$dir/mode" ]; then
		mode="$(rd "$dir/mode")"
		[ "$mode" = "disabled" ] && return 1
	fi
	raw="$(rd "$path")"
	is_signed_int "$raw" || return 1
	[ "$rej_zero" = "1" ] && [ "$raw" -eq 0 ] && return 1
	case "$raw" in
		-19|-22|-400|-1023|-40960|-40000|-273000|-274000) return 1 ;;
	esac
	if [ "$raw" -lt "$min_mc" ] || [ "$raw" -gt "$max_mc" ]; then
		return 1
	fi
	if [ "$raw" -ge 0 ]; then
		echo $(( (raw + 50) / 100 ))
	else
		echo $(( (raw - 50) / 100 ))
	fi
	return 0
}

# Read /sys/class/power_supply/battery/temp (tenths of C) with safe bounds [-20.0 C, 100.0 C].
psy_batt_temp_deci() {
	local raw
	raw="$(rd /sys/class/power_supply/battery/temp)"
	is_signed_int "$raw" || return 1
	case "$raw" in
		-400|-1023|-40960) return 1 ;;
	esac
	if [ "$raw" -lt -200 ] || [ "$raw" -gt 1000 ]; then
		return 1
	fi
	echo "$raw"
	return 0
}

# Read /sys/class/power_supply/battery/current_now and normalize to mA.
# Latch uA mode for this boot once a value outside [-25000, 25000] is seen,
# so subsequent low trickle/bypass currents are still converted from uA to mA.
psy_batt_current_ma() {
	local raw bid cache_bid="" cache_unit="" unit="ma" tmp
	raw="$(rd /sys/class/power_supply/battery/current_now)"
	is_signed_int "$raw" || { echo 0; return 0; }
	bid="$(sys_boot_id)"
	if [ -r "$CURR_UNIT_CACHE" ]; then
		read -r cache_bid cache_unit < "$CURR_UNIT_CACHE" 2>/dev/null || true
		[ "$cache_bid" = "$bid" ] && [ "$cache_unit" = "ua" ] && unit="ua"
	fi
	if [ "$raw" -gt 25000 ] || [ "$raw" -lt -25000 ]; then
		if [ "$unit" != "ua" ]; then
			unit="ua"
			mkdir -p "$DATA_DIR" 2>/dev/null || true
			tmp="$CURR_UNIT_CACHE.tmp.$$"
			if printf '%s %s\n' "$bid" "ua" > "$tmp" 2>/dev/null; then
				mv -f "$tmp" "$CURR_UNIT_CACHE" 2>/dev/null || rm -f "$tmp" 2>/dev/null
			else
				rm -f "$tmp" 2>/dev/null
			fi
		fi
	fi
	if [ "$unit" = "ua" ]; then
		if [ "$raw" -ge 0 ]; then
			echo $(( (raw + 500) / 1000 ))
		else
			echo $(( (raw - 500) / 1000 ))
		fi
	else
		echo "$raw"
	fi
}

# On-demand display fallback for skin/shell temperature when horae shell_front/frame/back
# all read 0 or invalid. Requires `timeout` to prevent blocking; parses ONLY
# "Current temperatures from HAL:" from `dumpsys thermalservice` (never "Cached temperatures:").
read_skin_hal_deci() {
	command -v timeout >/dev/null 2>&1 && command -v dumpsys >/dev/null 2>&1 || return 1
	local out val
	out="$(timeout 1 dumpsys thermalservice 2>/dev/null)" || return 1
	[ -n "$out" ] || return 1
	val="$(printf '%s\n' "$out" | awk '
		/Current temperatures from HAL:/ { in_hal=1; next }
		in_hal && /Cached temperatures:/ { exit }
		in_hal && !/^[ \t]/ && NF > 0 { exit }
		in_hal && /Temperature\{/ && /mType=3([,} ]|$)/ {
			if (match($0, /mValue=-?[0-9]+(\.[0-9]+)?/)) {
				v = substr($0, RSTART + 7, RLENGTH - 7) + 0
				if (v > 0.5 && v <= 90.0) {
					d = int(v * 10 + 0.5)
					if ($0 ~ /mName=(skin|SKIN|virtual-skin|shell)([,} ]|$)/) {
						pref = d; has_pref = 1; exit
					}
					if (!has_any) { any = d; has_any = 1 }
				}
			}
		}
		END {
			if (has_pref) print pref
			else if (has_any) print any
			else exit 1
		}
	' 2>/dev/null)" || return 1
	is_signed_int "$val" || return 1
	if [ "$val" -lt 5 ] || [ "$val" -gt 900 ]; then
		return 1
	fi
	echo "$val"
	return 0
}

# Scan and cache thermal zone paths for this boot using one awk process (never caches temps).
tz_load_paths() {
	local tz_cache="$DATA_DIR/.tz_cache"
	local want_hdr="V2:$(sys_boot_id)"
	local hdr=""
	TZ_BATT=""; TZ_SHELL_BACK=""; TZ_SHELL_FRAME=""; TZ_SHELL_FRONT=""
	TZ_BTB=""; TZ_CPUS=""
	if [ -r "$tz_cache" ]; then
		{
			IFS= read -r hdr
			IFS= read -r TZ_BATT
			IFS= read -r TZ_SHELL_BACK
			IFS= read -r TZ_SHELL_FRAME
			IFS= read -r TZ_SHELL_FRONT
			IFS= read -r TZ_BTB
			IFS= read -r TZ_CPUS
		} < "$tz_cache"
	fi
	local need_scan=0
	[ "$hdr" = "$want_hdr" ] || need_scan=1
	[ -n "$TZ_CPUS" ] && [ -n "$TZ_BATT" ] || need_scan=1
	[ -n "$TZ_SHELL_BACK" ] || [ -n "$TZ_SHELL_FRAME" ] || [ -n "$TZ_SHELL_FRONT" ] || need_scan=1
	if [ "$need_scan" -eq 0 ] && [ -n "$TZ_BATT" ] && [ ! -r "$TZ_BATT" ]; then
		need_scan=1
	fi
	if [ "$need_scan" -eq 1 ]; then
		TZ_BATT=""; TZ_SHELL_BACK=""; TZ_SHELL_FRAME=""; TZ_SHELL_FRONT=""
		TZ_BTB=""; TZ_CPUS=""
		local tz scanned=""
		set --
		for tz in /sys/class/thermal/thermal_zone*; do
			[ -r "$tz/type" ] && [ -r "$tz/temp" ] && set -- "$@" "$tz/type"
		done
		if [ "$#" -gt 0 ]; then
			scanned="$(awk '
				BEGIN {
					for (i = 1; i < ARGC; i++) {
						f = ARGV[i]
						r = (getline t < f)
						close(f)
						if (r <= 0) continue
						gsub(/^[ \t\r\n]+|[ \t\r\n]+$/, "", t)
						if (t == "") continue
						p = f; sub(/\/type$/, "/temp", p)
						if (t == "battery" && batt == "") batt = p
						else if (t == "shell_back" && sb == "") sb = p
						else if (t == "shell_frame" && sf == "") sf = p
						else if (t == "shell_front" && sfr == "") sfr = p
						else if (index(t, "btb") > 0 && t !~ /^sys-therm/ && t !~ /^PhoneTemp/) {
							btb = (btb == "" ? p : btb " " p)
						} else if (t ~ /^(cpu-0-|cpu-1-|cpuss-|gpuss-)/ && t !~ /-(step|crit|hyst|max|avg|vts)$/) {
							cpus = (cpus == "" ? p : cpus " " p)
						}
					}
					printf "%s\n%s\n%s\n%s\n%s\n%s\n", batt, sb, sf, sfr, btb, cpus
					exit
				}
			' "$@" 2>/dev/null)" || scanned=""
			if [ -n "$scanned" ]; then
				{
					IFS= read -r TZ_BATT
					IFS= read -r TZ_SHELL_BACK
					IFS= read -r TZ_SHELL_FRAME
					IFS= read -r TZ_SHELL_FRONT
					IFS= read -r TZ_BTB
					IFS= read -r TZ_CPUS
				} <<EOF
$scanned
EOF
			fi
		fi
		mkdir -p "$DATA_DIR" 2>/dev/null
		local tz_tmp="$tz_cache.tmp.$$"
		if printf '%s\n%s\n%s\n%s\n%s\n%s\n%s\n' \
			"$want_hdr" "$TZ_BATT" "$TZ_SHELL_BACK" "$TZ_SHELL_FRAME" "$TZ_SHELL_FRONT" "$TZ_BTB" "$TZ_CPUS" \
			> "$tz_tmp" 2>/dev/null; then
			mv -f "$tz_tmp" "$tz_cache" 2>/dev/null || rm -f "$tz_tmp" 2>/dev/null
		else
			rm -f "$tz_tmp" 2>/dev/null
		fi
	fi
}

# Single-awk live temperature collector (avoids per-sensor cat/tr forks; safe against -ENODATA).
collect_temps_batch() {
	tz_load_paths
	T_BATT=""; T_BATT_SRC="none"
	T_SHELL=""; T_SHELL_SRC="none"
	T_BTB=""; T_BTB_SRC="none"
	T_HOT=""; T_HOT_SRC="none"
	local out
	out="$(awk \
		-v tz_batt="$TZ_BATT" \
		-v tz_sb="$TZ_SHELL_BACK" \
		-v tz_sf="$TZ_SHELL_FRAME" \
		-v tz_sfr="$TZ_SHELL_FRONT" \
		-v tz_btb="$TZ_BTB" \
		-v tz_cpus="$TZ_CPUS" \
		'
		function read1(p,   r, s) {
			if (p == "") return ""
			r = (getline s < p)
			close(p)
			if (r <= 0) return ""
			gsub(/^[ \t\r\n]+|[ \t\r\n]+$/, "", s)
			return s
		}
		function tz_deci(p, min_mc, max_mc, rej_zero,   mp, m, s, v) {
			if (p == "") return "N"
			mp = p; sub(/\/temp$/, "/mode", mp)
			m = read1(mp)
			if (m == "disabled") return "N"
			s = read1(p)
			if (s !~ /^-?[0-9]+$/) return "N"
			v = s + 0
			if (rej_zero && v == 0) return "N"
			if (v == -19 || v == -22 || v == -400 || v == -1023 || v == -40960 || v == -40000 || v == -273000 || v == -274000) return "N"
			if (v < min_mc || v > max_mc) return "N"
			return (v >= 0) ? int((v + 50) / 100) : int((v - 50) / 100)
		}
		function psy_batt(p,   s, v) {
			s = read1(p)
			if (s !~ /^-?[0-9]+$/) return "N"
			v = s + 0
			if (v == -400 || v == -1023 || v == -40960) return "N"
			if (v < -200 || v > 1000) return "N"
			return v
		}
		BEGIN {
			bt = psy_batt("/sys/class/power_supply/battery/temp")
			if (bt != "N") {
				bt_src = "power_supply"
			} else {
				bt = tz_deci(tz_batt, -20000, 100000, 0)
				bt_src = (bt != "N") ? "thermal_zone" : "none"
			}

			st = tz_deci(tz_sb, 1000, 90000, 1)
			if (st != "N") st_src = "shell_back"
			else {
				st = tz_deci(tz_sf, 1000, 90000, 1)
				if (st != "N") st_src = "shell_frame"
				else {
					st = tz_deci(tz_sfr, 1000, 90000, 1)
					st_src = (st != "N") ? "shell_front" : "none"
				}
			}

			btb = "N"; btb_src = "none"
			n = split(tz_btb, arr, " ")
			for (i = 1; i <= n; i++) {
				d = tz_deci(arr[i], -10000, 110000, 1)
				if (d != "N" && (btb == "N" || (d + 0) > (btb + 0))) {
					btb = d; btb_src = "thermal_zone"
				}
			}

			hot = "N"; hot_src = "none"
			n = split(tz_cpus, arr, " ")
			for (i = 1; i <= n; i++) {
				d = tz_deci(arr[i], 1000, 125000, 1)
				if (d != "N" && (hot == "N" || (d + 0) > (hot + 0))) {
					hot = d; hot_src = "live_tz"
				}
			}

			printf "%s %s %s %s %s %s %s %s\n", bt, bt_src, st, st_src, btb, btb_src, hot, hot_src
			exit
		}
	' 2>/dev/null)" || return 0
	[ -n "$out" ] || return 0
	read -r T_BATT T_BATT_SRC T_SHELL T_SHELL_SRC T_BTB T_BTB_SRC T_HOT T_HOT_SRC <<EOF
$out
EOF
	[ "$T_BATT" = "N" ] && T_BATT=""
	[ "$T_SHELL" = "N" ] && T_SHELL=""
	[ "$T_BTB" = "N" ] && T_BTB=""
	[ "$T_HOT" = "N" ] && T_HOT=""
}

# ---- Deep Sleep Sync & Hardware Sleep Telemetry (read-only; fixed 7+6=13 denominator; AOSD-only hw sleep) ----
DS_REG_DEVS="16500000.rsc:drv@2:rpmh-regulator-cxlvl 16500000.rsc:drv@2:rpmh-regulator-mxlvl 16500000.rsc:drv@2:rpmh-regulator-mmcxlvl 16500000.rsc:drv@2:rpmh-regulator-ldog3 16500000.rsc:drv@2:rpmh-regulator-ldoi3 16500000.rsc:drv@2:rpmh-regulator-ldob12 16500000.rsc:drv@2:rpmh-regulator-ldob13"
DS_BUS_DEVS="1600000.interconnect 16e0000.interconnect 24100000.interconnect soc:interconnect@0 soc:interconnect@1 100000.clock-controller"

deep_sleep_collect_status() {
	DS_SYNC_ENABLED=0
	boot_flag DEEP_SLEEP_SYNC && DS_SYNC_ENABLED=1

	DS_REG_TOTAL=7; DS_REG_OK=0; DS_REG_UNSYNCED=0; DS_REG_MISSING=7
	DS_BUS_TOTAL=6; DS_BUS_OK=0; DS_BUS_UNSYNCED=0; DS_BUS_MISSING=6
	DS_SYNC_TOTAL=13; DS_SYNC_OK=0; DS_SYNC_UNSYNCED=0; DS_SYNC_MISSING=13

	DS_UART_PRESENT=0; DS_UART_BOUND=0
	if [ -d /sys/bus/platform/devices/a9c000.qcom,qup_uart ]; then
		DS_UART_PRESENT=1
		[ -e /sys/bus/platform/devices/a9c000.qcom,qup_uart/driver ] && DS_UART_BOUND=1
	fi

	DS_SUSP_OK_AVAIL=0; DS_SUSP_OK=""
	DS_SUSP_FAIL_AVAIL=0; DS_SUSP_FAIL=""
	DS_LAST_FAIL_DEV=""; DS_LAST_FAIL_ERRNO=""; DS_LAST_FAIL_STEP=""
	DS_AOSD_AVAIL=0; DS_AOSD_CNT=""; DS_AOSD_MS=""; DS_AOSD_SRC="none"
	DS_CXSD_AVAIL=0; DS_CXSD_CNT=""; DS_CXSD_MS=""; DS_CXSD_SRC="none"

	local out
	out="$(awk -v reg_list="$DS_REG_DEVS" -v bus_list="$DS_BUS_DEVS" '
		function read1(p,   r, s) {
			r = (getline s < p)
			close(p)
			if (r <= 0) return "__MISSING__"
			gsub(/^[ \t\r\n]+|[ \t\r\n]+$/, "", s)
			return s
		}
		function hex2dec(s,   i, c, v, n) {
			s = tolower(s)
			if (s == "") return -1
			n = 0
			for (i = 1; i <= length(s); i++) {
				c = substr(s, i, 1)
				v = index("0123456789abcdef", c) - 1
				if (v < 0) return -1
				n = n * 16 + v
			}
			return n
		}
		function read_qcom_stat(p, res,   line, got_c, got_t, c, t) {
			got_c = 0; got_t = 0
			while ((getline line < p) > 0) {
				gsub(/\r$/, "", line)
				if (line ~ /^Count:[ \t]+[0-9]+$/) {
					sub(/^Count:[ \t]+/, "", line)
					c = line + 0; got_c = 1
				} else if (line ~ /^Accumulated Duration:[ \t]+[0-9]+$/) {
					sub(/^Accumulated Duration:[ \t]+/, "", line)
					t = line + 0; got_t = 1
				}
			}
			close(p)
			if (got_c && got_t) {
				res["cnt"] = sprintf("%.0f", c)
				res["ms"] = sprintf("%.0f", int(t / 19200))
				return 1
			}
			return 0
		}
		BEGIN {
			reg_ok = 0; reg_un = 0; reg_miss = 0
			n = split(reg_list, a, " ")
			for (i = 1; i <= n; i++) {
				v = read1("/sys/bus/platform/devices/" a[i] "/state_synced")
				if (v == "__MISSING__") reg_miss++
				else if (v == "1") reg_ok++
				else reg_un++
			}
			bus_ok = 0; bus_un = 0; bus_miss = 0
			n = split(bus_list, b, " ")
			for (i = 1; i <= n; i++) {
				v = read1("/sys/bus/platform/devices/" b[i] "/state_synced")
				if (v == "__MISSING__") bus_miss++
				else if (v == "1") bus_ok++
				else bus_un++
			}

			so = read1("/sys/power/suspend_stats/success")
			if (so ~ /^[0-9]+$/) { so_ok = 1 } else { so_ok = 0; so = "N" }
			sf = read1("/sys/power/suspend_stats/fail")
			if (sf ~ /^[0-9]+$/) { sf_ok = 1 } else { sf_ok = 0; sf = "N" }

			aosd_ok = 0; aosd_c = "N"; aosd_m = "N"; aosd_src = "none"
			cxsd_ok = 0; cxsd_c = "N"; cxsd_m = "N"; cxsd_src = "none"
			p = "/sys/module/oplus_rpmh_statics/soc_sleep/oplus_rpmh_stats"
			while ((getline line < p) > 0) {
				nf = split(line, f, ":")
				if (nf < 3) continue
				k = f[1]; gsub(/[ \t\r\n]/, "", k)
				hc = f[2]; gsub(/[ \t\r\n]/, "", hc)
				hm = f[3]; gsub(/[ \t\r\n]/, "", hm)
				if (k == "vlow" && !aosd_ok) {
					c = hex2dec(hc); m = hex2dec(hm)
					if (c >= 0 && m >= 0) {
						aosd_ok = 1; aosd_c = sprintf("%.0f", c); aosd_m = sprintf("%.0f", m); aosd_src = "oplus_rpmh_statics"
					}
				} else if (k == "vmin" && !cxsd_ok) {
					c = hex2dec(hc); m = hex2dec(hm)
					if (c >= 0 && m >= 0) {
						cxsd_ok = 1; cxsd_c = sprintf("%.0f", c); cxsd_m = sprintf("%.0f", m); cxsd_src = "oplus_rpmh_statics"
					}
				}
			}
			close(p)

			if (!aosd_ok && read_qcom_stat("/sys/kernel/debug/qcom_stats/aosd", qa)) {
				aosd_ok = 1; aosd_c = qa["cnt"]; aosd_m = qa["ms"]; aosd_src = "qcom_stats"
			}
			if (!cxsd_ok && read_qcom_stat("/sys/kernel/debug/qcom_stats/cxsd", qc)) {
				cxsd_ok = 1; cxsd_c = qc["cnt"]; cxsd_m = qc["ms"]; cxsd_src = "qcom_stats"
			}

			printf "%d %d %d %d %d %d %d %s %d %s %d %s %s %s %d %s %s %s\n", \
				reg_ok, reg_un, reg_miss, bus_ok, bus_un, bus_miss, \
				so_ok, so, sf_ok, sf, \
				aosd_ok, aosd_c, aosd_m, aosd_src, \
				cxsd_ok, cxsd_c, cxsd_m, cxsd_src
			exit
		}
	' 2>/dev/null)" || out=""

	if [ -n "$out" ]; then
		read -r DS_REG_OK DS_REG_UNSYNCED DS_REG_MISSING DS_BUS_OK DS_BUS_UNSYNCED DS_BUS_MISSING \
			DS_SUSP_OK_AVAIL DS_SUSP_OK DS_SUSP_FAIL_AVAIL DS_SUSP_FAIL \
			DS_AOSD_AVAIL DS_AOSD_CNT DS_AOSD_MS DS_AOSD_SRC \
			DS_CXSD_AVAIL DS_CXSD_CNT DS_CXSD_MS DS_CXSD_SRC <<EOF
$out
EOF
	fi

	is_uint "$DS_REG_OK" || DS_REG_OK=0
	is_uint "$DS_REG_UNSYNCED" || DS_REG_UNSYNCED=0
	is_uint "$DS_REG_MISSING" || DS_REG_MISSING=7
	is_uint "$DS_BUS_OK" || DS_BUS_OK=0
	is_uint "$DS_BUS_UNSYNCED" || DS_BUS_UNSYNCED=0
	is_uint "$DS_BUS_MISSING" || DS_BUS_MISSING=6
	DS_SYNC_OK=$((DS_REG_OK + DS_BUS_OK))
	DS_SYNC_UNSYNCED=$((DS_REG_UNSYNCED + DS_BUS_UNSYNCED))
	DS_SYNC_MISSING=$((DS_REG_MISSING + DS_BUS_MISSING))

	[ "$DS_SUSP_OK" = "N" ] && DS_SUSP_OK=""
	[ "$DS_SUSP_FAIL" = "N" ] && DS_SUSP_FAIL=""
	[ "$DS_AOSD_CNT" = "N" ] && DS_AOSD_CNT=""
	[ "$DS_AOSD_MS" = "N" ] && DS_AOSD_MS=""
	[ "$DS_CXSD_CNT" = "N" ] && DS_CXSD_CNT=""
	[ "$DS_CXSD_MS" = "N" ] && DS_CXSD_MS=""

	if [ "$DS_SUSP_FAIL_AVAIL" = "1" ] && is_uint "$DS_SUSP_FAIL" && [ "$DS_SUSP_FAIL" != "0" ]; then
		DS_LAST_FAIL_DEV="$(rd /sys/power/suspend_stats/last_failed_dev)"
		local _fe
		_fe="$(rd /sys/power/suspend_stats/last_failed_errno)"
		is_signed_int "$_fe" && DS_LAST_FAIL_ERRNO="$_fe"
		DS_LAST_FAIL_STEP="$(rd /sys/power/suspend_stats/last_failed_step)"
	fi

	if [ "$DS_SYNC_OK" -eq "$DS_SYNC_TOTAL" ]; then
		DS_SYNC_STATE="synced"
	elif [ "$DS_SYNC_MISSING" -eq "$DS_SYNC_TOTAL" ]; then
		DS_SYNC_STATE="unavailable"
	elif [ "$DS_SYNC_OK" -gt 0 ]; then
		DS_SYNC_STATE="partial"
	else
		DS_SYNC_STATE="unsynced"
	fi

	# Hardware deep sleep status is strictly based on valid AOSD records (never s2idle suspend_stats).
	if [ "$DS_AOSD_AVAIL" != "1" ] || ! is_uint "$DS_AOSD_CNT"; then
		DS_ACTUAL_STATE="unavailable"
	elif [ "$DS_AOSD_CNT" != "0" ]; then
		DS_ACTUAL_STATE="aosd_recorded"
	else
		DS_ACTUAL_STATE="no_aosd_yet"
	fi
}

deep_sleep_status_json() {
	deep_sleep_collect_status
	local susp_avail=0 rpmh_avail=0
	{ [ "$DS_SUSP_OK_AVAIL" = "1" ] || [ "$DS_SUSP_FAIL_AVAIL" = "1" ]; } && susp_avail=1
	{ [ "$DS_AOSD_AVAIL" = "1" ] || [ "$DS_CXSD_AVAIL" = "1" ]; } && rpmh_avail=1
	printf '{"sync_enabled":%d,"sync_state":"%s","sync_ok":%d,"sync_unsynced":%d,"sync_missing":%d,"sync_total":%d,"reg_ok":%d,"reg_unsynced":%d,"reg_missing":%d,"reg_total":%d,"bus_ok":%d,"bus_unsynced":%d,"bus_missing":%d,"bus_total":%d,"uart_present":%d,"uart_bound":%d,"actual_state":"%s","suspend_avail":%d,"suspend_ok_avail":%d,"suspend_fail_avail":%d,"suspend_success":%s,"suspend_fail":%s,"last_failed_dev":"%s","last_failed_errno":%s,"last_failed_step":"%s","rpmh_avail":%d,"aosd_avail":%d,"aosd_src":"%s","aosd_count":%s,"aosd_ms":%s,"cxsd_avail":%d,"cxsd_src":"%s","cxsd_count":%s,"cxsd_ms":%s}' \
		"$DS_SYNC_ENABLED" "$(json_esc "$DS_SYNC_STATE")" \
		"$DS_SYNC_OK" "$DS_SYNC_UNSYNCED" "$DS_SYNC_MISSING" "$DS_SYNC_TOTAL" \
		"$DS_REG_OK" "$DS_REG_UNSYNCED" "$DS_REG_MISSING" "$DS_REG_TOTAL" \
		"$DS_BUS_OK" "$DS_BUS_UNSYNCED" "$DS_BUS_MISSING" "$DS_BUS_TOTAL" \
		"$DS_UART_PRESENT" "$DS_UART_BOUND" \
		"$(json_esc "$DS_ACTUAL_STATE")" \
		"$susp_avail" "${DS_SUSP_OK_AVAIL:-0}" "${DS_SUSP_FAIL_AVAIL:-0}" \
		"$(json_uint_or_null "$DS_SUSP_OK")" "$(json_uint_or_null "$DS_SUSP_FAIL")" \
		"$(json_esc "$DS_LAST_FAIL_DEV")" "$(json_int_or_null "$DS_LAST_FAIL_ERRNO")" "$(json_esc "$DS_LAST_FAIL_STEP")" \
		"$rpmh_avail" "${DS_AOSD_AVAIL:-0}" "$(json_esc "$DS_AOSD_SRC")" \
		"$(json_uint_or_null "$DS_AOSD_CNT")" "$(json_uint_or_null "$DS_AOSD_MS")" \
		"${DS_CXSD_AVAIL:-0}" "$(json_esc "$DS_CXSD_SRC")" \
		"$(json_uint_or_null "$DS_CXSD_CNT")" "$(json_uint_or_null "$DS_CXSD_MS")"
}

cmd_sleep_get() {
	local sjson ts
	sjson="$(deep_sleep_status_json)"
	ts="$(date +%s 2>/dev/null || echo 0)"
	is_uint "$ts" || ts=0
	printf '{"ok":true,"sample_ts":%s,"deep_sleep":%s}\n' "$ts" "$sjson"
}

vot_set() {
	local name="$1" active="$2" val="$3" rc=0
	local dir="/proc/oplus-votable/$name"
	[ -d "$dir" ] || return 1
	if [ "$active" = "1" ]; then
		wr "$dir/force_val" "$val" && wr "$dir/force_active" "1"
	else
		wr "$dir/force_active" "0" || rc=1
		wr "$dir/force_val" "0" || rc=1
		return "$rc"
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
	WALT_MODE="balanced"
	WALT_OPT=1
	DEEP_SLEEP_SYNC=1
	ART_ISA_OPT=1
	PTSHARE_AUTO=1
}

read_walt_mode_from_file() {
	local file="$1" key value found=""
	[ -r "$file" ] || return 1
	while IFS='=' read -r key value; do
		value="$(printf '%s' "$value" | tr -d '\r')"
		[ "$key" = "WALT_MODE" ] || continue
		case "$value" in
			system|powersave|balanced|performance) found="$value" ;;
		esac
	done < "$file"
	[ -n "$found" ] || return 1
	printf '%s' "$found"
	return 0
}

load_walt_conf() {
	local saved_mode=""
	WALT_OPT=1
	WALT_MODE="balanced"
	read_settings "$TUNING_CONF" WALT_OPT
	if saved_mode="$(read_walt_mode_from_file "$TUNING_CONF")"; then
		WALT_MODE="$saved_mode"
		if [ "$WALT_MODE" = "system" ]; then
			WALT_OPT=0
		else
			WALT_OPT=1
		fi
	else
		# Legacy migration: WALT_OPT=0 stops all intervention; WALT_OPT=1 migrates to daily balanced.
		if [ "${WALT_OPT:-1}" -eq 0 ]; then
			WALT_MODE="system"
			WALT_OPT=0
		else
			WALT_MODE="balanced"
			WALT_OPT=1
		fi
	fi
}

load_tuning_conf() {
	load_tuning_defaults
	read_settings "$TUNING_CONF" KSWAPD_SWAPPINESS DIRECT_SWAPPINESS MAX_COMP_PCT RECOMP DEDUP WATERMARK_SCALE_FACTOR VFS_CACHE_PRESSURE DIRTY_RATIO DIRTY_BACKGROUND_RATIO COMPACTION_PROACTIVENESS WALT_OPT DEEP_SLEEP_SYNC ART_ISA_OPT PTSHARE_AUTO
	load_walt_conf
}

save_tuning_conf() {
	if [ "$WALT_MODE" = "system" ]; then
		WALT_OPT=0
	else
		WALT_OPT=1
	fi
	local tmp="$TUNING_CONF.tmp.$$"
	if ! cat > "$tmp" <<EOF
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
WALT_MODE=$WALT_MODE
WALT_OPT=$WALT_OPT
DEEP_SLEEP_SYNC=$DEEP_SLEEP_SYNC
ART_ISA_OPT=$ART_ISA_OPT
PTSHARE_AUTO=$PTSHARE_AUTO
EOF
	then
		rm -f "$tmp" 2>/dev/null
		return 1
	fi
	if ! mv -f "$tmp" "$TUNING_CONF" 2>/dev/null; then
		rm -f "$tmp" 2>/dev/null
		return 1
	fi
	return 0
}

# ---- memcomp Boot Compressor Config (matches post-fs-data.sh select_memcomp; never sourced) ----
read_memcomp_conf() {
	MEMCOMP_COMPRESSOR="lz4"
	if [ -f "$MEMCOMP_CONF" ] && [ ! -L "$MEMCOMP_CONF" ] && [ -r "$MEMCOMP_CONF" ] && {
		printf 'COMPRESSOR=zstd\n' | cmp -s - "$MEMCOMP_CONF" ||
		printf 'COMPRESSOR=zstd' | cmp -s - "$MEMCOMP_CONF"
	}; then
		MEMCOMP_COMPRESSOR="zstd"
	fi
}

save_memcomp_conf() {
	case "$MEMCOMP_COMPRESSOR" in
		lz4|zstd) ;;
		*) return 1 ;;
	esac
	local tmp="$MEMCOMP_CONF.tmp.$$"
	rm -f "$tmp" 2>/dev/null
	printf 'COMPRESSOR=%s\n' "$MEMCOMP_COMPRESSOR" > "$tmp" 2>/dev/null || {
		rm -f "$tmp" 2>/dev/null
		return 1
	}
	if ! mv -f "$tmp" "$MEMCOMP_CONF" 2>/dev/null; then
		rm -f "$tmp" 2>/dev/null
		return 1
	fi
	chmod 0644 "$MEMCOMP_CONF" 2>/dev/null || true
	return 0
}

memcomp_actual_algo() {
	local a=""
	if [ -r /sys/kernel/mm/memcomp/compressor ]; then
		a="$(rd /sys/kernel/mm/memcomp/compressor)"
	fi
	if [ -z "$a" ] && [ -r /sys/kernel/mm/memcomp/algorithm ]; then
		a="$(rd /sys/kernel/mm/memcomp/algorithm)"
	fi
	printf '%s' "$a"
}

memcomp_collect_status() {
	read_memcomp_conf
	MC_OK=0
	MC_ALGO="none"
	MC_BOOT_SUPPORTED=0
	MC_BOOT_COMP=""
	MC_BOOT_STATE="unsupported"
	MC_NEXT_COMP="$MEMCOMP_COMPRESSOR"
	MC_REBOOT_PENDING=0

	if [ -d /sys/kernel/mm/memcomp ]; then
		MC_OK=1
		MC_ALGO="$(memcomp_actual_algo)"
		[ -z "$MC_ALGO" ] && MC_ALGO="unknown"
	fi
	if [ -e /sys/kernel/mm/memcomp/boot_compressor ]; then
		if [ ! -r /sys/kernel/mm/memcomp/boot_compressor ]; then
			MC_BOOT_SUPPORTED=0
			MC_BOOT_COMP=""
			MC_BOOT_STATE="unreadable"
		else
			MC_BOOT_SUPPORTED=1
			MC_BOOT_COMP="$(rd /sys/kernel/mm/memcomp/boot_compressor)"
			case "$MC_BOOT_COMP" in
				lz4|zstd)
					{ [ "$MC_ALGO" = "none" ] || [ "$MC_ALGO" = "unknown" ]; } && MC_ALGO="$MC_BOOT_COMP"
					if [ "$MC_BOOT_COMP" = "$MC_NEXT_COMP" ]; then
						MC_BOOT_STATE="matched"
						MC_REBOOT_PENDING=0
					else
						MC_BOOT_STATE="mismatch"
						MC_REBOOT_PENDING=1
					fi
					;;
				pending)
					MC_BOOT_STATE="pending"
					MC_REBOOT_PENDING=0
					;;
				disabled)
					MC_BOOT_STATE="disabled"
					MC_REBOOT_PENDING=0
					;;
				*)
					MC_BOOT_STATE="unreadable"
					MC_REBOOT_PENDING=0
					;;
			esac
		fi
	fi
}

cmd_memcomp_get() {
	memcomp_collect_status
	printf '{"ok":true,"has_memcomp":%d,"algo":"%s","boot_compressor":"%s","boot_compressor_supported":%d,"boot_state":"%s","next_compressor":"%s","reboot_pending":%d}\n' \
		"$MC_OK" "$(json_esc "$MC_ALGO")" "$(json_esc "$MC_BOOT_COMP")" "$MC_BOOT_SUPPORTED" "$(json_esc "$MC_BOOT_STATE")" "$(json_esc "$MC_NEXT_COMP")" "$MC_REBOOT_PENDING"
}

cmd_memcomp_set() {
	local req="$1"
	case "$req" in
		compressor=*) req="${req#*=}" ;;
	esac
	case "$req" in
		lz4|zstd) ;;
		*) fail "仅支持 lz4 或 zstd" ;;
	esac
	[ -e /sys/kernel/mm/memcomp/boot_compressor ] || fail "当前内核不支持启动切换 memcomp 算法"
	[ -r /sys/kernel/mm/memcomp/boot_compressor ] || fail "memcomp 启动状态节点不可读"
	MEMCOMP_COMPRESSOR="$req"
	save_memcomp_conf || fail "写入 memcomp 配置失败"
	klog "memcomp next-boot compressor saved: $MEMCOMP_COMPRESSOR"
	cmd_memcomp_get
}

apply_vm_tuning() {
	local actual_mc_algo boot_mc_state="" eff_recomp="$RECOMP" eff_dedup="$DEDUP"
	actual_mc_algo="$(memcomp_actual_algo)"
	if [ -e /sys/kernel/mm/memcomp/boot_compressor ]; then
		if [ -r /sys/kernel/mm/memcomp/boot_compressor ]; then
			boot_mc_state="$(rd /sys/kernel/mm/memcomp/boot_compressor)"
			[ "$boot_mc_state" = "lz4" ] || { eff_recomp=0; eff_dedup=0; }
		else
			eff_recomp=0
			eff_dedup=0
		fi
	elif [ "$actual_mc_algo" != "lz4" ]; then
		eff_recomp=0
		eff_dedup=0
	fi
	if [ -w /sys/module/memcomp/parameters/kswapd_swappiness ]; then
		wr /sys/module/memcomp/parameters/kswapd_swappiness "$KSWAPD_SWAPPINESS"
		wr /sys/module/memcomp/parameters/direct_swappiness "$DIRECT_SWAPPINESS"
		wr /sys/module/memcomp/parameters/max_stored_pct "$MAX_COMP_PCT"
	elif [ -w /sys/kernel/mm/memcomp/kswapd_swappiness ]; then
		wr /sys/kernel/mm/memcomp/kswapd_swappiness "$KSWAPD_SWAPPINESS"
		wr /sys/kernel/mm/memcomp/direct_swappiness "$DIRECT_SWAPPINESS"
		wr /sys/kernel/mm/memcomp/max_comp_pct "$MAX_COMP_PCT"
	else
		wr /proc/sys/vm/swappiness "$KSWAPD_SWAPPINESS"
		wr /proc/sys/vm/page-cluster 0
	fi
	if [ -w /sys/kernel/mm/memcomp/recomp_enable ]; then
		wr /sys/kernel/mm/memcomp/recomp_enable "$eff_recomp"
	elif [ -w /sys/kernel/mm/memcomp/recomp ]; then
		wr /sys/kernel/mm/memcomp/recomp "$eff_recomp"
	fi
	if [ -w /sys/kernel/mm/memcomp/recomp_dict_enable ]; then
		wr /sys/kernel/mm/memcomp/recomp_dict_enable 0
	elif [ -w /sys/kernel/mm/memcomp/recomp_dict ]; then
		wr /sys/kernel/mm/memcomp/recomp_dict 0
	fi
	if [ -w /sys/kernel/mm/memcomp/dedup_enable ]; then
		wr /sys/kernel/mm/memcomp/dedup_enable "$eff_dedup"
	elif [ -w /sys/kernel/mm/memcomp/dedup ]; then
		wr /sys/kernel/mm/memcomp/dedup "$eff_dedup"
	fi
	wr /proc/sys/vm/watermark_scale_factor "$WATERMARK_SCALE_FACTOR"
	wr /proc/sys/vm/vfs_cache_pressure "$VFS_CACHE_PRESSURE"
	wr /proc/sys/vm/dirty_ratio "$DIRTY_RATIO"
	wr /proc/sys/vm/dirty_background_ratio "$DIRTY_BACKGROUND_RATIO"
	wr /proc/sys/vm/compaction_proactiveness "$COMPACTION_PROACTIVENESS"
	[ -w /proc/sys/vm/ptshare_auto ] && wr /proc/sys/vm/ptshare_auto "$PTSHARE_AUTO"
	# Re-assert settings that Android init.rc overrides after kernel boot.
	wr /sys/kernel/mm/lru_gen/enabled 3
	wr /proc/sys/kernel/printk_devkmsg "ratelimit"
	wr /proc/sys/kernel/sched_schedstats 0
	wr /proc/sys/kernel/printk "3 4 1 3"
	# UFS 4.0 block queue: disable per-I/O stats overhead & trim read-ahead to 128KB (runtime device nodes)
	for _q in /sys/block/sd*/queue; do
		[ -d "$_q" ] || continue
		wr "$_q/iostats" 0
		wr "$_q/read_ahead_kb" 128
	done
	# Wi-Fi RX RPS: spread wlan0 softirqs across middle Oryon cores cpu2-5 (0x3c), keeping cpu0 & cpu6-7 clean
	for _r in /sys/class/net/wlan0/queues/rx-*/rps_cpus; do
		[ -w "$_r" ] && wr "$_r" "3c"
	done
	wr /sys/kernel/tracing/tracing_on 0
	return 0
}

apply_tuning() {
	local rc=0
	load_tuning_conf
	apply_vm_tuning
	apply_walt || rc=$?
	return "$rc"
}

# ---- WALT Daily Scheduling (system / powersave / balanced / performance) ----
walt_boot_id() {
	local bid
	bid="$(rd /proc/sys/kernel/random/boot_id)"
	if [ -n "$bid" ]; then
		printf '%s' "$bid"
		return 0
	fi
	bid="$(awk '/^btime / {print $2; exit}' /proc/stat 2>/dev/null)"
	printf '%s' "${bid:-unknown}"
}

walt_flock_bin() {
	if [ -x /system/bin/flock ]; then
		printf '%s' /system/bin/flock
		return 0
	fi
	command -v flock 2>/dev/null || return 1
}

walt_pid_start() {
	local pid="$1" stat_line rest state st
	[ -r "/proc/$pid/stat" ] || return 1
	stat_line="$(cat "/proc/$pid/stat" 2>/dev/null)" || return 1
	case "$stat_line" in
		*') '*) rest="${stat_line##*) }" ;;
		*) return 1 ;;
	esac
	set -- $rest
	state="$1"
	st="${20}"
	[ -n "$state" ] && [ "$state" != "Z" ] && is_uint "$st" || return 1
	printf '%s' "$st"
}

walt_owner_is_stale() {
	local owner="$1" bid pid start cur_bid cur_start
	[ -n "$owner" ] || return 1
	IFS=':' read -r bid pid start <<EOF
$owner
EOF
	is_uint "$pid" && is_uint "$start" && [ -n "$bid" ] || return 0
	cur_bid="$(walt_boot_id)"
	[ "$bid" = "$cur_bid" ] || return 0
	[ -d "/proc/$pid" ] || return 0
	cur_start="$(walt_pid_start "$pid")" || return 0
	[ "$cur_start" = "$start" ] || return 0
	return 1
}

walt_lock() {
	mkdir -p "$DATA_DIR" 2>/dev/null || return 1
	WALT_LOCK_MODE=""
	WALT_LOCK_OWNER=""
	local flock_bin tries=0 owner="" cur_owner="" my_start="" my_owner="" tmp_owner=""
	local reclaim_dir="$WALT_LOCK_DIR.reclaim" stale_dir=""

	if flock_bin="$(walt_flock_bin)"; then
		( : >> "$WALT_LOCK_FILE" ) 2>/dev/null || return 1
		exec 9>>"$WALT_LOCK_FILE" || return 1
		while ! "$flock_bin" -n 9 2>/dev/null; do
			tries=$((tries + 1))
			if [ "$tries" -ge 30 ]; then
				exec 9>&-
				return 1
			fi
			if ! sleep 0.1 2>/dev/null; then
				sleep 1
				tries=$((tries + 4))
			fi
		done
		WALT_LOCK_MODE="flock"
		return 0
	fi

	my_start="$(walt_pid_start "$$")" || my_start="0"
	my_owner="$(walt_boot_id):$$:$my_start"
	while ! mkdir "$WALT_LOCK_DIR" 2>/dev/null; do
		tries=$((tries + 1))
		owner="$(rd "$WALT_LOCK_DIR/owner")"
		if { [ -n "$owner" ] && walt_owner_is_stale "$owner"; } ||
		   { [ -z "$owner" ] && [ "$tries" -ge 10 ]; }; then
			if mkdir "$reclaim_dir" 2>/dev/null; then
				cur_owner="$(rd "$WALT_LOCK_DIR/owner")"
				stale_dir=""
				if { [ -n "$owner" ] && [ "$cur_owner" = "$owner" ]; } ||
				   { [ -z "$owner" ] && [ -z "$cur_owner" ]; }; then
					stale_dir="$WALT_LOCK_DIR.stale.$$"
					if mv "$WALT_LOCK_DIR" "$stale_dir" 2>/dev/null; then
						rm -rf "$stale_dir" 2>/dev/null
					else
						stale_dir=""
					fi
				fi
				rmdir "$reclaim_dir" 2>/dev/null || true
				if [ -n "$stale_dir" ] && [ "$tries" -lt 30 ]; then
					continue
				fi
			fi
		fi
		[ "$tries" -ge 30 ] && return 1
		if ! sleep 0.1 2>/dev/null; then
			sleep 1
			tries=$((tries + 4))
		fi
	done
	tmp_owner="$WALT_LOCK_DIR/.owner.$$"
	if ! printf '%s\n' "$my_owner" > "$tmp_owner" 2>/dev/null ||
	   ! mv -f "$tmp_owner" "$WALT_LOCK_DIR/owner" 2>/dev/null; then
		rm -f "$tmp_owner" 2>/dev/null
		rmdir "$WALT_LOCK_DIR" 2>/dev/null || true
		return 1
	fi
	WALT_LOCK_MODE="mkdir"
	WALT_LOCK_OWNER="$my_owner"
	return 0
}

walt_unlock() {
	local flock_bin cur_owner
	if [ "$WALT_LOCK_MODE" = "flock" ]; then
		flock_bin="$(walt_flock_bin)" || flock_bin="flock"
		"$flock_bin" -u 9 2>/dev/null || true
		exec 9>&-
	elif [ "$WALT_LOCK_MODE" = "mkdir" ] && [ -n "$WALT_LOCK_OWNER" ]; then
		cur_owner="$(rd "$WALT_LOCK_DIR/owner")"
		if [ "$cur_owner" = "$WALT_LOCK_OWNER" ]; then
			rm -f "$WALT_LOCK_DIR/owner" "$WALT_LOCK_DIR/.owner.$$" 2>/dev/null
			rmdir "$WALT_LOCK_DIR" 2>/dev/null || true
		fi
	fi
	WALT_LOCK_MODE=""
	WALT_LOCK_OWNER=""
}

walt_state_is_current_boot() {
	local bid sbid
	[ -r "$WALT_STATE" ] || return 1
	bid="$(walt_boot_id)"
	sbid="$(awk -F'\t' '$1=="BOOT_ID"{print $2; exit}' "$WALT_STATE" 2>/dev/null)"
	[ -n "$bid" ] && [ "$bid" = "$sbid" ]
}

walt_state_lookup() {
	local target_path="$1"
	[ -r "$WALT_STATE" ] || return 1
	awk -F'\t' -v p="$target_path" '$1=="NODE" && $2==p {print $3 "\t" $4; found=1; exit} END {exit !found}' "$WALT_STATE" 2>/dev/null
}

walt_val_matches() {
	local path="$1" cur="$2" target="$3"
	[ "$cur" = "$target" ] && return 0
	case "$path" in
		*/cpu.uclamp.min|*/cpu.uclamp.max)
			[ "$cur" = "${target}.00" ] && return 0
			[ "$target" = "100" ] && [ "$cur" = "max" ] && return 0
			;;
	esac
	return 1
}

# Ignore Perf HAL entries left in tracking state by older profiles this boot.
walt_is_perf_hal_node() {
	case "$1" in
		/sys/devices/system/cpu/cpufreq/policy[06]/walt/pl|\
		/sys/devices/system/cpu/cpufreq/policy0/walt/hispeed_load|\
		/sys/devices/system/cpu/cpufreq/policy0/walt/up_rate_limit_us|\
		/dev/cpuctl/top-app/cpu.uclamp.min) return 0 ;;
		*) return 1 ;;
	esac
}

walt_profile_params() {
	# Leave both PL nodes, P0 hispeed_load and up_rate_limit_us, and top-app
	# uclamp.min to vendor.qti.hardware.perf2 for dynamic boosts.
	local mode="$1"
	case "$mode" in
		powersave)
			WP_P0_RTG=748800; WP_P0_DN=500
			WP_P6_HL=90; WP_P6_HF=1401600; WP_P6_RTG=1017600; WP_P6_UP=2000; WP_P6_DN=500
			WP_CONS_PL=0; WP_IN_MS=40; WP_UC_LS=1; WP_DISP_LS=0
			return 0
			;;
		balanced)
			# 120Hz daily smoothness: conservative PL + quick ramp + gentle hold, no freq cap or bg throttle.
			WP_P0_RTG=1152000; WP_P0_DN=2000
			WP_P6_HL=80; WP_P6_HF=1689600; WP_P6_RTG=1401600; WP_P6_UP=500;  WP_P6_DN=1000
			WP_CONS_PL=1; WP_IN_MS=60; WP_UC_LS=1; WP_DISP_LS=1
			return 0
			;;
		performance)
			WP_P0_RTG=1401600; WP_P0_DN=3000
			WP_P6_HL=75; WP_P6_HF=2073600; WP_P6_RTG=1689600; WP_P6_UP=500;  WP_P6_DN=2000
			WP_CONS_PL=0; WP_IN_MS=80; WP_UC_LS=1; WP_DISP_LS=1
			return 0
			;;
		*) return 1 ;;
	esac
}

walt_emit_profile() {
	local mode="$1" p0_walt="$2" p6_walt="$3"
	walt_profile_params "$mode" || return 1
	if [ "$p0_walt" = "1" ]; then
		printf '%s\t%s\n' \
			"/sys/devices/system/cpu/cpufreq/policy0/walt/rtg_boost_freq" "$WP_P0_RTG" \
			"/sys/devices/system/cpu/cpufreq/policy0/walt/down_rate_limit_us" "$WP_P0_DN"
	fi
	if [ "$p6_walt" = "1" ]; then
		printf '%s\t%s\n' \
			"/sys/devices/system/cpu/cpufreq/policy6/walt/hispeed_load" "$WP_P6_HL" \
			"/sys/devices/system/cpu/cpufreq/policy6/walt/hispeed_freq" "$WP_P6_HF" \
			"/sys/devices/system/cpu/cpufreq/policy6/walt/rtg_boost_freq" "$WP_P6_RTG" \
			"/sys/devices/system/cpu/cpufreq/policy6/walt/up_rate_limit_us" "$WP_P6_UP" \
			"/sys/devices/system/cpu/cpufreq/policy6/walt/down_rate_limit_us" "$WP_P6_DN"
	fi
	if [ "$p0_walt" = "1" ] || [ "$p6_walt" = "1" ]; then
		printf '%s\t%s\n' \
			"/proc/sys/walt/sched_conservative_pl" "$WP_CONS_PL" \
			"/proc/sys/walt/input_boost/input_boost_ms" "$WP_IN_MS" \
			"/dev/cpuctl/top-app/cpu.uclamp.latency_sensitive" "$WP_UC_LS" \
			"/dev/cpuctl/display/cpu.uclamp.latency_sensitive" "$WP_DISP_LS"
	fi
}

apply_walt_locked() {
	# Caller holds walt_lock. Re-read config under lock to avoid stale concurrent writes.
	load_walt_conf
	local bid tab
	bid="$(walt_boot_id)"
	tab="$(printf '\t')"

	# Discard tracking state from any previous boot.
	if [ -e "$WALT_STATE" ] && ! walt_state_is_current_boot; then
		rm -f "$WALT_STATE" "$WALT_RESTORE_INFO" 2>/dev/null
	fi

	if [ "$WALT_MODE" = "system" ]; then
		if walt_state_is_current_boot; then
			local tag path orig last cur restored=0 skipped=0 failed=0 keep_err=0
			local keep_tmp="$WALT_STATE.keep.$$"
			if ! : > "$keep_tmp" 2>/dev/null; then
				keep_tmp=""
				keep_err=1
			fi
			while IFS="$tab" read -r tag path orig last; do
				[ "$tag" = "NODE" ] || continue
				[ -n "$path" ] || continue
				walt_is_perf_hal_node "$path" && continue
				if [ ! -r "$path" ] || [ ! -w "$path" ]; then
					failed=$((failed + 1))
					if [ -n "$keep_tmp" ]; then
						printf 'NODE\t%s\t%s\t%s\n' "$path" "$orig" "$last" >> "$keep_tmp" 2>/dev/null || keep_err=1
					else
						keep_err=1
					fi
					continue
				fi
				cur="$(rd "$path")"
				if [ -z "$cur" ]; then
					failed=$((failed + 1))
					if [ -n "$keep_tmp" ]; then
						printf 'NODE\t%s\t%s\t%s\n' "$path" "$orig" "$last" >> "$keep_tmp" 2>/dev/null || keep_err=1
					else
						keep_err=1
					fi
					continue
				fi
				if [ "$cur" = "$last" ]; then
					if [ "$cur" = "$orig" ] || wr "$path" "$orig"; then
						restored=$((restored + 1))
					else
						failed=$((failed + 1))
						if [ -n "$keep_tmp" ]; then
							printf 'NODE\t%s\t%s\t%s\n' "$path" "$orig" "$last" >> "$keep_tmp" 2>/dev/null || keep_err=1
						else
							keep_err=1
						fi
					fi
				else
					skipped=$((skipped + 1))
				fi
			done < "$WALT_STATE"
			if [ "$failed" -gt 0 ] || [ "$keep_err" -ne 0 ]; then
				if [ "$keep_err" -eq 0 ] && [ -n "$keep_tmp" ] && [ -s "$keep_tmp" ]; then
					local rem_tmp="$WALT_STATE.tmp.$$"
					if { printf 'BOOT_ID\t%s\nPROFILE\t%s\nAPPLIED_AT\t%s\n' "$bid" "system" "$(date +%s 2>/dev/null || echo 0)" && cat "$keep_tmp"; } > "$rem_tmp" 2>/dev/null; then
						mv -f "$rem_tmp" "$WALT_STATE" 2>/dev/null || rm -f "$rem_tmp" 2>/dev/null
					else
						rm -f "$rem_tmp" 2>/dev/null
					fi
				fi
				[ -n "$keep_tmp" ] && rm -f "$keep_tmp" 2>/dev/null
				klog "walt -> system partial failure: restored=$restored skipped=$skipped failed=$failed keep_err=$keep_err"
				return 1
			fi
			[ -n "$keep_tmp" ] && rm -f "$keep_tmp" 2>/dev/null
			rm -f "$WALT_STATE" 2>/dev/null
			local rtmp="$WALT_RESTORE_INFO.tmp.$$"
			printf 'BOOT_ID\t%s\nRESTORED\t%d\nSKIPPED\t%d\n' "$bid" "$restored" "$skipped" > "$rtmp" 2>/dev/null &&
				mv -f "$rtmp" "$WALT_RESTORE_INFO" 2>/dev/null || rm -f "$rtmp" 2>/dev/null
			klog "walt -> system: restored=$restored skipped_overwritten=$skipped"
		fi
		return 0
	fi

	local gov0 gov6 p0_walt=0 p6_walt=0
	gov0="$(rd /sys/devices/system/cpu/cpufreq/policy0/scaling_governor)"
	gov6="$(rd /sys/devices/system/cpu/cpufreq/policy6/scaling_governor)"
	[ "$gov0" = "walt" ] && p0_walt=1
	[ "$gov6" = "walt" ] && p6_walt=1
	if [ "$p0_walt" -eq 0 ] && [ "$p6_walt" -eq 0 ]; then
		klog "walt: skipped apply ($WALT_MODE), governor is not walt (p0=${gov0:-none} p6=${gov6:-none})"
		return 0
	fi

	mkdir -p "$DATA_DIR" 2>/dev/null || return 1
	local tmp_state="$WALT_STATE.tmp.$$"
	local prof_file="$DATA_DIR/.walt_prof.$$"
	if ! walt_emit_profile "$WALT_MODE" "$p0_walt" "$p6_walt" > "$prof_file" 2>/dev/null; then
		rm -f "$prof_file" 2>/dev/null
		return 1
	fi

	if ! printf 'BOOT_ID\t%s\nPROFILE\t%s\nAPPLIED_AT\t%s\n' "$bid" "$WALT_MODE" "$(date +%s 2>/dev/null || echo 0)" > "$tmp_state" 2>/dev/null; then
		rm -f "$prof_file" "$tmp_state" 2>/dev/null
		return 1
	fi
	local has_prev=0 write_err=0 state_err=0 applied_cnt=0
	walt_state_is_current_boot && has_prev=1

	local path target cur after prev old_orig old_last eff_orig
	while IFS="$tab" read -r path target; do
		[ -n "$path" ] || continue
		old_orig=""; old_last=""
		if [ "$has_prev" -eq 1 ]; then
			prev="$(walt_state_lookup "$path" 2>/dev/null)" || prev=""
			if [ -n "$prev" ]; then
				IFS="$tab" read -r old_orig old_last <<EOF
$prev
EOF
			fi
		fi
		if [ ! -r "$path" ] || [ ! -w "$path" ]; then
			if [ -n "$old_last" ] && [ "$old_last" != "$old_orig" ]; then
				write_err=$((write_err + 1))
				printf 'NODE\t%s\t%s\t%s\n' "$path" "$old_orig" "$old_last" >> "$tmp_state" 2>/dev/null || state_err=1
			fi
			continue
		fi
		cur="$(rd "$path")"
		if [ -z "$cur" ]; then
			if [ -n "$old_last" ] && [ "$old_last" != "$old_orig" ]; then
				write_err=$((write_err + 1))
				printf 'NODE\t%s\t%s\t%s\n' "$path" "$old_orig" "$old_last" >> "$tmp_state" 2>/dev/null || state_err=1
			fi
			continue
		fi
		if [ -n "$old_last" ] && [ "$cur" = "$old_last" ]; then
			eff_orig="$old_orig"
		else
			eff_orig="$cur"
		fi
		if walt_val_matches "$path" "$cur" "$target"; then
			after="$cur"
		else
			if ! wr "$path" "$target"; then
				write_err=$((write_err + 1))
				if [ -n "$old_last" ] && [ "$cur" = "$old_last" ] && [ "$cur" != "$old_orig" ]; then
					printf 'NODE\t%s\t%s\t%s\n' "$path" "$old_orig" "$old_last" >> "$tmp_state" 2>/dev/null || state_err=1
				fi
				continue
			fi
			after="$(rd "$path")"
			if [ -z "$after" ]; then
				write_err=$((write_err + 1))
				if [ -n "$old_last" ] && [ "$cur" = "$old_last" ] && [ "$cur" != "$old_orig" ]; then
					printf 'NODE\t%s\t%s\t%s\n' "$path" "$old_orig" "$old_last" >> "$tmp_state" 2>/dev/null || state_err=1
				fi
				continue
			fi
		fi
		if walt_val_matches "$path" "$after" "$target"; then
			applied_cnt=$((applied_cnt + 1))
		fi
		if [ "$after" != "$eff_orig" ]; then
			printf 'NODE\t%s\t%s\t%s\n' "$path" "$eff_orig" "$after" >> "$tmp_state" 2>/dev/null || state_err=1
		fi
	done < "$prof_file"

	# Selectively restore any node modified earlier this boot that is no longer part of the active profile.
	if [ "$has_prev" -eq 1 ]; then
		local tag p_path p_orig p_last
		while IFS="$tab" read -r tag p_path p_orig p_last; do
			[ "$tag" = "NODE" ] || continue
			walt_is_perf_hal_node "$p_path" && continue
			awk -F'\t' -v p="$p_path" '$1==p{found=1;exit} END{exit !found}' "$prof_file" 2>/dev/null && continue
			if [ ! -r "$p_path" ] || [ ! -w "$p_path" ]; then
				write_err=$((write_err + 1))
				printf 'NODE\t%s\t%s\t%s\n' "$p_path" "$p_orig" "$p_last" >> "$tmp_state" 2>/dev/null || state_err=1
				continue
			fi
			cur="$(rd "$p_path")"
			if [ -z "$cur" ]; then
				write_err=$((write_err + 1))
				printf 'NODE\t%s\t%s\t%s\n' "$p_path" "$p_orig" "$p_last" >> "$tmp_state" 2>/dev/null || state_err=1
				continue
			fi
			if [ "$cur" = "$p_last" ] && [ "$cur" != "$p_orig" ]; then
				if ! wr "$p_path" "$p_orig"; then
					write_err=$((write_err + 1))
					printf 'NODE\t%s\t%s\t%s\n' "$p_path" "$p_orig" "$p_last" >> "$tmp_state" 2>/dev/null || state_err=1
				fi
			fi
		done < "$WALT_STATE"
	fi

	rm -f "$prof_file" "$WALT_RESTORE_INFO" 2>/dev/null
	if [ "$state_err" -ne 0 ] || ! mv -f "$tmp_state" "$WALT_STATE" 2>/dev/null; then
		rm -f "$tmp_state" 2>/dev/null
		klog "walt: failed to persist state ($WALT_MODE)"
		return 1
	fi
	if [ "$write_err" -gt 0 ]; then
		klog "walt: apply ($WALT_MODE) finished with write_err=$write_err"
		return 1
	fi
	klog "walt: applied ($WALT_MODE) nodes=$applied_cnt (p0=${gov0:-none} p6=${gov6:-none})"
	return 0
}

apply_walt() {
	walt_lock || { klog "walt: lock timeout, skipped"; return 1; }
	local rc=0
	apply_walt_locked || rc=$?
	walt_unlock
	return "$rc"
}

walt_check_pair() {
	local path="$1" cur="$2" target="$3"
	[ -n "$cur" ] || return 0
	WALT_AVAIL=$((WALT_AVAIL + 1))
	if walt_val_matches "$path" "$cur" "$target"; then
		WALT_MATCH=$((WALT_MATCH + 1))
	fi
}

walt_collect_status() {
	load_walt_conf
	local bid tab
	bid="$(walt_boot_id)"
	tab="$(printf '\t')"

	WALT_GOV0="$(rd /sys/devices/system/cpu/cpufreq/policy0/scaling_governor)"
	WALT_GOV6="$(rd /sys/devices/system/cpu/cpufreq/policy6/scaling_governor)"
	local p0_walt=0 p6_walt=0
	[ "$WALT_GOV0" = "walt" ] && p0_walt=1
	[ "$WALT_GOV6" = "walt" ] && p6_walt=1

	LV_P0_PL=""; LV_P0_HL=""; LV_P0_RTG=""; LV_P0_UP=""; LV_P0_DN=""
	LV_P6_PL=""; LV_P6_HL=""; LV_P6_HF=""; LV_P6_RTG=""; LV_P6_UP=""; LV_P6_DN=""
	LV_CONS_PL=""; LV_IN_MS=""; LV_UC_MIN=""; LV_UC_LS=""; LV_DISP_LS=""

	if [ "$p0_walt" -eq 1 ]; then
		LV_P0_PL="$(rd /sys/devices/system/cpu/cpufreq/policy0/walt/pl)"
		LV_P0_HL="$(rd /sys/devices/system/cpu/cpufreq/policy0/walt/hispeed_load)"
		LV_P0_RTG="$(rd /sys/devices/system/cpu/cpufreq/policy0/walt/rtg_boost_freq)"
		LV_P0_UP="$(rd /sys/devices/system/cpu/cpufreq/policy0/walt/up_rate_limit_us)"
		LV_P0_DN="$(rd /sys/devices/system/cpu/cpufreq/policy0/walt/down_rate_limit_us)"
	fi
	if [ "$p6_walt" -eq 1 ]; then
		LV_P6_PL="$(rd /sys/devices/system/cpu/cpufreq/policy6/walt/pl)"
		LV_P6_HL="$(rd /sys/devices/system/cpu/cpufreq/policy6/walt/hispeed_load)"
		LV_P6_HF="$(rd /sys/devices/system/cpu/cpufreq/policy6/walt/hispeed_freq)"
		LV_P6_RTG="$(rd /sys/devices/system/cpu/cpufreq/policy6/walt/rtg_boost_freq)"
		LV_P6_UP="$(rd /sys/devices/system/cpu/cpufreq/policy6/walt/up_rate_limit_us)"
		LV_P6_DN="$(rd /sys/devices/system/cpu/cpufreq/policy6/walt/down_rate_limit_us)"
	fi
	LV_CONS_PL="$(rd /proc/sys/walt/sched_conservative_pl)"
	LV_IN_MS="$(rd /proc/sys/walt/input_boost/input_boost_ms)"
	LV_UC_MIN="$(rd /dev/cpuctl/top-app/cpu.uclamp.min)"
	LV_UC_LS="$(rd /dev/cpuctl/top-app/cpu.uclamp.latency_sensitive)"
	LV_DISP_LS="$(rd /dev/cpuctl/display/cpu.uclamp.latency_sensitive)"

	local perf_val
	WALT_PERF_HAL=0
	for perf_val in "$LV_P0_PL" "$LV_P6_PL" "$LV_P0_HL" "$LV_P0_UP" "$LV_UC_MIN"; do
		[ -n "$perf_val" ] && WALT_PERF_HAL=$((WALT_PERF_HAL + 1))
	done

	WALT_TRACKED=0; WALT_OWNED=0; WALT_OVERRIDDEN=0; WALT_LAST_PROFILE=""
	WALT_LAST_RESTORED=0; WALT_LAST_SKIPPED=0
	if walt_state_is_current_boot; then
		local tag f1 f2 f3 cur
		while IFS="$tab" read -r tag f1 f2 f3; do
			case "$tag" in
				PROFILE) WALT_LAST_PROFILE="$f1" ;;
				NODE)
					walt_is_perf_hal_node "$f1" && continue
					[ -r "$f1" ] || continue
					cur="$(rd "$f1")"
					[ -n "$cur" ] || continue
					WALT_TRACKED=$((WALT_TRACKED + 1))
					if [ "$cur" = "$f3" ]; then
						WALT_OWNED=$((WALT_OWNED + 1))
					else
						WALT_OVERRIDDEN=$((WALT_OVERRIDDEN + 1))
					fi
					;;
			esac
		done < "$WALT_STATE"
	fi
	if [ -r "$WALT_RESTORE_INFO" ]; then
		local rbid="" rrest=0 rskip=0 rk rv
		while IFS="$tab" read -r rk rv; do
			case "$rk" in
				BOOT_ID) rbid="$rv" ;;
				RESTORED) rrest="$rv" ;;
				SKIPPED) rskip="$rv" ;;
			esac
		done < "$WALT_RESTORE_INFO"
		if [ "$rbid" = "$bid" ]; then
			case "$rrest" in ''|*[!0-9]*) rrest=0 ;; esac
			case "$rskip" in ''|*[!0-9]*) rskip=0 ;; esac
			WALT_LAST_RESTORED="$rrest"
			WALT_LAST_SKIPPED="$rskip"
		fi
	fi

	WALT_AVAIL=0; WALT_MATCH=0; WALT_EFF_STATE="system"
	if [ "$WALT_MODE" = "system" ]; then
		WALT_EFF_STATE="system"
	elif [ "$p0_walt" -eq 0 ] && [ "$p6_walt" -eq 0 ]; then
		WALT_EFF_STATE="unsupported"
	elif walt_profile_params "$WALT_MODE"; then
		if [ "$p0_walt" -eq 1 ]; then
			walt_check_pair "/sys/devices/system/cpu/cpufreq/policy0/walt/rtg_boost_freq" "$LV_P0_RTG" "$WP_P0_RTG"
			walt_check_pair "/sys/devices/system/cpu/cpufreq/policy0/walt/down_rate_limit_us" "$LV_P0_DN" "$WP_P0_DN"
		fi
		if [ "$p6_walt" -eq 1 ]; then
			walt_check_pair "/sys/devices/system/cpu/cpufreq/policy6/walt/hispeed_load" "$LV_P6_HL" "$WP_P6_HL"
			walt_check_pair "/sys/devices/system/cpu/cpufreq/policy6/walt/hispeed_freq" "$LV_P6_HF" "$WP_P6_HF"
			walt_check_pair "/sys/devices/system/cpu/cpufreq/policy6/walt/rtg_boost_freq" "$LV_P6_RTG" "$WP_P6_RTG"
			walt_check_pair "/sys/devices/system/cpu/cpufreq/policy6/walt/up_rate_limit_us" "$LV_P6_UP" "$WP_P6_UP"
			walt_check_pair "/sys/devices/system/cpu/cpufreq/policy6/walt/down_rate_limit_us" "$LV_P6_DN" "$WP_P6_DN"
		fi
		walt_check_pair "/proc/sys/walt/sched_conservative_pl" "$LV_CONS_PL" "$WP_CONS_PL"
		walt_check_pair "/proc/sys/walt/input_boost/input_boost_ms" "$LV_IN_MS" "$WP_IN_MS"
		walt_check_pair "/dev/cpuctl/top-app/cpu.uclamp.latency_sensitive" "$LV_UC_LS" "$WP_UC_LS"
		walt_check_pair "/dev/cpuctl/display/cpu.uclamp.latency_sensitive" "$LV_DISP_LS" "$WP_DISP_LS"

		if [ "$WALT_AVAIL" -eq 0 ]; then
			WALT_EFF_STATE="unsupported"
		elif [ "$WALT_MATCH" -eq "$WALT_AVAIL" ]; then
			WALT_EFF_STATE="applied"
		elif [ "$WALT_MATCH" -gt 0 ]; then
			WALT_EFF_STATE="partial"
		else
			WALT_EFF_STATE="overridden"
		fi
	fi
}

walt_status_json() {
	walt_collect_status
	printf '{"configured":"%s","effective_state":"%s","gov_p0":"%s","gov_p6":"%s","available":%d,"matched":%d,"perf_hal_managed":%d,"tracked":%d,"owned":%d,"overridden":%d,"last_profile":"%s","last_restored":%d,"last_skipped":%d,"live":{"p0_pl":"%s","p0_hl":"%s","p0_rtg":"%s","p0_up":"%s","p0_down":"%s","p6_pl":"%s","p6_hl":"%s","p6_hf":"%s","p6_rtg":"%s","p6_up":"%s","p6_down":"%s","cons_pl":"%s","input_ms":"%s","uclamp_min":"%s","uclamp_ls":"%s","disp_ls":"%s"}}' \
		"$(json_esc "$WALT_MODE")" "$(json_esc "$WALT_EFF_STATE")" \
		"$(json_esc "$WALT_GOV0")" "$(json_esc "$WALT_GOV6")" \
		"$WALT_AVAIL" "$WALT_MATCH" "$WALT_PERF_HAL" "$WALT_TRACKED" "$WALT_OWNED" "$WALT_OVERRIDDEN" \
		"$(json_esc "$WALT_LAST_PROFILE")" "$WALT_LAST_RESTORED" "$WALT_LAST_SKIPPED" \
		"$(json_esc "$LV_P0_PL")" "$(json_esc "$LV_P0_HL")" "$(json_esc "$LV_P0_RTG")" "$(json_esc "$LV_P0_UP")" "$(json_esc "$LV_P0_DN")" \
		"$(json_esc "$LV_P6_PL")" "$(json_esc "$LV_P6_HL")" "$(json_esc "$LV_P6_HF")" "$(json_esc "$LV_P6_RTG")" "$(json_esc "$LV_P6_UP")" "$(json_esc "$LV_P6_DN")" \
		"$(json_esc "$LV_CONS_PL")" "$(json_esc "$LV_IN_MS")" "$(json_esc "$LV_UC_MIN")" "$(json_esc "$LV_UC_LS")" "$(json_esc "$LV_DISP_LS")"
}

cmd_walt_get() {
	local wjson
	wjson="$(walt_status_json)"
	load_walt_conf
	printf '{"ok":true,"walt_opt":%d,"walt_mode":"%s","walt":%s}\n' \
		"$WALT_OPT" "$(json_esc "$WALT_MODE")" "$wjson"
}

cmd_walt_set() {
	local req="$1"
	case "$req" in
		walt_mode=*) req="${req#*=}" ;;
	esac
	case "$req" in
		system|powersave|balanced|performance) ;;
		*) fail "invalid walt mode" ;;
	esac
	walt_lock || fail "调度锁繁忙，请稍后重试"
	load_tuning_conf
	WALT_MODE="$req"
	if [ "$WALT_MODE" = "system" ]; then
		WALT_OPT=0
	else
		WALT_OPT=1
	fi
	if ! save_tuning_conf; then
		walt_unlock
		fail "写入调度配置失败"
	fi
	if ! apply_walt_locked; then
		walt_unlock
		fail "应用调度参数失败"
	fi
	walt_unlock
	klog "walt mode updated: mode=$WALT_MODE"
	cmd_walt_get
}

vm_value() {
	local v
	v="$(rd "/proc/sys/vm/$1")"
	case "$v" in ''|*[!0-9]*) echo "$2" ;; *) echo "$v" ;; esac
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
	elif [ -r /sys/kernel/mm/memcomp/kswapd_swappiness ]; then
		cur_ks="$(rd /sys/kernel/mm/memcomp/kswapd_swappiness)"
		cur_ds="$(rd /sys/kernel/mm/memcomp/direct_swappiness)"
		cur_mp="$(rd /sys/kernel/mm/memcomp/max_comp_pct)"
	else
		cur_ks="$(rd /proc/sys/vm/swappiness)"
		cur_ds="$DIRECT_SWAPPINESS"; cur_mp="$MAX_COMP_PCT"
	fi
	if [ -r /sys/kernel/mm/memcomp/recomp_enable ]; then
		cur_rc="$(rd /sys/kernel/mm/memcomp/recomp_enable)"
	elif [ -r /sys/kernel/mm/memcomp/recomp ]; then
		cur_rc="$(rd /sys/kernel/mm/memcomp/recomp)"
	else
		cur_rc="$RECOMP"
	fi
	if [ -r /sys/kernel/mm/memcomp/dedup_enable ]; then
		cur_dd="$(rd /sys/kernel/mm/memcomp/dedup_enable)"
	elif [ -r /sys/kernel/mm/memcomp/dedup ]; then
		cur_dd="$(rd /sys/kernel/mm/memcomp/dedup)"
	else
		cur_dd="$DEDUP"
	fi
	local has_pt=0 cur_pt="$PTSHARE_AUTO"
	if [ -r /proc/sys/vm/ptshare_auto ]; then
		has_pt=1
		cur_pt="$(rd /proc/sys/vm/ptshare_auto)"
		case "$cur_pt" in 0|1) ;; *) cur_pt="$PTSHARE_AUTO" ;; esac
	fi
	memcomp_collect_status
	local wjson sjson ts
	wjson="$(walt_status_json)"
	sjson="$(deep_sleep_status_json)"
	ts="$(date +%s 2>/dev/null || echo 0)"
	is_uint "$ts" || ts=0
	printf '{"ok":true,"sample_ts":%s,"has_memcomp":%d,"has_ptshare":%d,"ram_gb":%d,"rec_ks":%d,"rec_ds":%d,"rec_mp":%d,"kswapd_swappiness":%s,"direct_swappiness":%s,"max_comp_pct":%s,"recomp":%s,"dedup":%s,"mc_algo":"%s","mc_boot_compressor":"%s","mc_boot_supported":%d,"mc_boot_state":"%s","mc_next_compressor":"%s","mc_reboot_pending":%d,"watermark_scale_factor":%s,"vfs_cache_pressure":%s,"dirty_ratio":%s,"dirty_background_ratio":%s,"compaction_proactiveness":%s,"walt_opt":%d,"walt_mode":"%s","walt":%s,"deep_sleep_sync":%d,"deep_sleep":%s,"art_isa_opt":%d,"ptshare_auto":%d}\n' \
		"$ts" "$has_mc" "$has_pt" "$MC_RAM_GB" "$MC_REC_KS" "$MC_REC_DS" "$MC_REC_MP" \
		"${cur_ks:-$KSWAPD_SWAPPINESS}" \
		"${cur_ds:-$DIRECT_SWAPPINESS}" \
		"${cur_mp:-$MAX_COMP_PCT}" \
		"${cur_rc:-$RECOMP}" \
		"${cur_dd:-$DEDUP}" \
		"$(json_esc "$MC_ALGO")" "$(json_esc "$MC_BOOT_COMP")" "$MC_BOOT_SUPPORTED" "$(json_esc "$MC_BOOT_STATE")" "$(json_esc "$MC_NEXT_COMP")" "$MC_REBOOT_PENDING" \
		"$(vm_value watermark_scale_factor "$WATERMARK_SCALE_FACTOR")" \
		"$(vm_value vfs_cache_pressure "$VFS_CACHE_PRESSURE")" \
		"$(vm_value dirty_ratio "$DIRTY_RATIO")" \
		"$(vm_value dirty_background_ratio "$DIRTY_BACKGROUND_RATIO")" \
		"$(vm_value compaction_proactiveness "$COMPACTION_PROACTIVENESS")" \
		"$WALT_OPT" "$(json_esc "$WALT_MODE")" "$wjson" "$DEEP_SLEEP_SYNC" "$sjson" "$ART_ISA_OPT" "$cur_pt"
}

cmd_tuning_set() {
	walt_lock || fail "调优锁繁忙，请稍后重试"
	load_tuning_conf
	local arg k v explicit_mode="" legacy_opt="" walt_touched=0
	for arg in "$@"; do
		k="${arg%%=*}"
		v="${arg#*=}"
		if [ "$k" = "walt_mode" ]; then
			case "$v" in
				system|powersave|balanced|performance)
					explicit_mode="$v"
					walt_touched=1
					;;
			esac
			continue
		fi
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
			deep_sleep_sync) [ "$v" -le 1 ] && DEEP_SLEEP_SYNC="$v" ;;
			art_isa_opt) [ "$v" -le 1 ] && ART_ISA_OPT="$v" ;;
			walt_opt) [ "$v" -le 1 ] && { legacy_opt="$v"; walt_touched=1; } ;;
			ptshare_auto) [ "$v" -le 1 ] && PTSHARE_AUTO="$v" ;;
		esac
	done
	if [ -n "$explicit_mode" ]; then
		WALT_MODE="$explicit_mode"
		if [ "$WALT_MODE" = "system" ]; then
			WALT_OPT=0
		else
			WALT_OPT=1
		fi
	elif [ -n "$legacy_opt" ]; then
		if [ "$legacy_opt" -eq 0 ]; then
			WALT_MODE="system"
			WALT_OPT=0
		else
			[ "$WALT_MODE" = "system" ] && WALT_MODE="balanced"
			WALT_OPT=1
		fi
	fi
	if ! save_tuning_conf; then
		walt_unlock
		fail "写入调优配置失败"
	fi
	if [ "$walt_touched" -eq 1 ] && ! apply_walt_locked; then
		walt_unlock
		fail "应用调度参数失败"
	fi
	walt_unlock
	apply_vm_tuning
	klog "tuning updated: ks=$KSWAPD_SWAPPINESS ds=$DIRECT_SWAPPINESS mp=$MAX_COMP_PCT wm=$WATERMARK_SCALE_FACTOR vfs=$VFS_CACHE_PRESSURE walt=$WALT_MODE"
	cmd_tuning_get
}

cmd_tuning_reset() {
	walt_lock || fail "调优锁繁忙，请稍后重试"
	load_tuning_defaults
	if ! save_tuning_conf; then
		walt_unlock
		fail "写入默认调优配置失败"
	fi
	if ! apply_walt_locked; then
		walt_unlock
		fail "应用默认调度参数失败"
	fi
	walt_unlock
	apply_vm_tuning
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
	read_settings "$SVOOC_CONF" SVOOC_MAX_MA SVOOC_SHELL_EMUL_C CHG_UP_LIMIT PLC_BYPASS VOOC_DISABLE
}

save_svooc_conf() {
	local tmp="$SVOOC_CONF.tmp.$$"
	rm -f "$tmp" 2>/dev/null
	if ! cat > "$tmp" 2>/dev/null <<EOF
SVOOC_MAX_MA=$SVOOC_MAX_MA
SVOOC_SHELL_EMUL_C=$SVOOC_SHELL_EMUL_C
CHG_UP_LIMIT=$CHG_UP_LIMIT
PLC_BYPASS=$PLC_BYPASS
VOOC_DISABLE=$VOOC_DISABLE
EOF
	then
		rm -f "$tmp" 2>/dev/null
		return 1
	fi
	chmod 0644 "$tmp" 2>/dev/null || true
	if ! mv -f "$tmp" "$SVOOC_CONF" 2>/dev/null; then
		rm -f "$tmp" 2>/dev/null
		return 1
	fi
	return 0
}

release_svooc_overrides() {
	local force="${1:-0}" err=0 emul_path
	if [ "$force" != "1" ] && [ ! -e "$DATA_DIR/.svooc_active" ]; then
		return 0
	fi
	if [ -d /proc/oplus-votable/VOOC_DISABLE ]; then
		vot_set VOOC_DISABLE 0 0 || err=1
	fi
	if [ -w /sys/class/oplus_chg/common/chg_up_limit ]; then
		wr /sys/class/oplus_chg/common/chg_up_limit 100 || err=1
	fi
	if [ -d /proc/oplus-votable/CHG_DISABLE ]; then
		vot_set CHG_DISABLE 0 0 || err=1
	fi
	if [ -w /sys/class/oplus_chg/common/plc ]; then
		wr /sys/class/oplus_chg/common/plc 0 || err=1
	fi
	if [ -d /proc/oplus-votable/VOOC_CURR ]; then
		vot_set VOOC_CURR 0 0 || err=1
	fi
	emul_path="$(find_shell_back_emul 2>/dev/null)"
	if [ -n "$emul_path" ] && [ -w "$emul_path" ]; then
		wr "$emul_path" 0 || err=1
	fi
	if [ "$err" -eq 0 ]; then
		rm -f "$DATA_DIR/.svooc_active" 2>/dev/null || err=1
	fi
	return "$err"
}

apply_svooc_once() {
	load_svooc_conf
	local online proto batt_temp emul_path
	online="$(rd /sys/class/power_supply/usb/online)"
	[ -z "$online" ] && online=0
	proto="$(rd /sys/class/oplus_chg/common/protocol_type)"
	[ -z "$proto" ] && proto=0
	batt_temp="$(rd /sys/class/power_supply/battery/temp)"
	case "$batt_temp" in ''|*[!0-9]*) batt_temp=480 ;; esac

	# cvchg 2.4.3 owns SVOOC by default. Release our overrides once on reset.
	local settings="$SVOOC_MAX_MA $SVOOC_SHELL_EMUL_C $CHG_UP_LIMIT $PLC_BYPASS $VOOC_DISABLE"
	if [ "$settings" = "0 0 0 0 0" ]; then
		release_svooc_overrides 0
		return $?
	fi
	[ -e "$DATA_DIR/.svooc_active" ] || { mkdir -p "$DATA_DIR" && touch "$DATA_DIR/.svooc_active"; }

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
			if [ "$proto" = 14 ] || [ "$proto" = 2 ] || [ "$proto" = 1 ]; then
				wr "$emul_path" $((SVOOC_SHELL_EMUL_C * 100))
			fi
		elif [ -n "$emul_path" ] && [ "$SVOOC_SHELL_EMUL_C" = "0" ]; then
			# Only clear if cvchg is not actively injecting (when on SVOOC or unplugged)
			if [ "$proto" = 14 ] || [ "$proto" = 2 ] || [ "$proto" = 1 ]; then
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
	save_svooc_conf || fail "写入 SVOOC 配置失败"
	apply_svooc_once || true
	klog "svooc/plc updated: max_ma=$SVOOC_MAX_MA shell=$SVOOC_SHELL_EMUL_C limit=$CHG_UP_LIMIT plc=$PLC_BYPASS vooc_dis=$VOOC_DISABLE"
	cmd_svooc_get
}

cmd_svooc_reset() {
	load_svooc_defaults
	if ! save_svooc_conf; then
		release_svooc_overrides 0 || true
		fail "写入 SVOOC 默认配置失败"
	fi
	apply_svooc_once || true
	klog "svooc/plc reset to defaults"
	local emul_path
	emul_path="$(find_shell_back_emul 2>/dev/null)"
	[ -n "$emul_path" ] && wr "$emul_path" 0
	cmd_svooc_get
}

record_charge_sample() {
	local sess_file="$1"
	local now soc vbat_uv batt_temp proto vbat_mv ibat_ma cell_mult abs_ma p_w10
	now="$(date +%s 2>/dev/null || echo 0)"
	soc="$(rd /sys/class/power_supply/battery/capacity)"
	vbat_uv="$(rd /sys/class/power_supply/battery/voltage_now)"
	proto="$(rd /sys/class/oplus_chg/common/protocol_type)"
	is_uint "$now" || now=0
	is_uint "$soc" || soc=0
	is_uint "$vbat_uv" || vbat_uv=0
	is_uint "$proto" || proto=0

	batt_temp=""
	if ! batt_temp="$(psy_batt_temp_deci)"; then
		tz_load_paths
		if [ -n "$TZ_BATT" ]; then
			batt_temp="$(tz_read_deci "$TZ_BATT" -20000 100000 0)" || batt_temp=""
		fi
	fi
	is_signed_int "$batt_temp" || batt_temp=-9999

	vbat_mv="$vbat_uv"
	[ "$vbat_mv" -gt 20000 ] && vbat_mv=$((vbat_mv / 1000))
	ibat_ma="$(psy_batt_current_ma)"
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

svooc_daemon_cleanup() {
	[ "$SVOOC_DAEMON_CLEANED" = "1" ] && return 0
	SVOOC_DAEMON_CLEANED=1
	release_thermal || true
	release_svooc_overrides 0 || true
	rm -f "$DATA_DIR/.active_session" "$DATA_DIR/.thermal_tripped" 2>/dev/null
	if [ "$(rd "$SVOOC_PIDFILE")" = "$$" ]; then
		rm -f "$SVOOC_PIDFILE" 2>/dev/null
	fi
}

cmd_svooc_daemon() {
	daemon_running >/dev/null && return 0
	mkdir -p "$SESS_DIR" "$LOG_DIR" 2>/dev/null || true
	local pid_tmp="$SVOOC_PIDFILE.tmp.$$"
	if ! printf '%s\n' "$$" > "$pid_tmp" 2>/dev/null || ! mv -f "$pid_tmp" "$SVOOC_PIDFILE" 2>/dev/null; then
		rm -f "$pid_tmp" 2>/dev/null
		return 1
	fi
	SVOOC_DAEMON_CLEANED=0
	trap 'svooc_daemon_cleanup; exit 0' TERM INT HUP
	trap 'svooc_daemon_cleanup' EXIT
	klog "daemon started (pid=$$)"
	local cur_sess="" last_rec=0 now online
	while enabled "$MODDIR"; do
		online="$(rd /sys/class/power_supply/usb/online)"
		cmd_thermal_apply || true
		# WALT is applied at boot (+25s settle) and on explicit user changes only;
		# never poll/overwrite ColorOS urcc scene transitions in the background loop.
		now="$(date +%s 2>/dev/null || echo 0)"
		is_uint "$now" || now=0
		if [ "$online" = 1 ]; then
			apply_svooc_once || true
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
				apply_svooc_once || true
				cur_sess=""
				rm -f "$DATA_DIR/.active_session" 2>/dev/null
			fi
		fi
		if [ "$online" = 1 ]; then sleep 5; else sleep 30; fi
	done
	# Disable/remove can be marked while the phone is still charging.
	svooc_daemon_cleanup
}

# ---- Overview JSON ----
cmd_overview() {
	local detail_mode=1
	case "$1" in
		quick|light) detail_mode=0 ;;
	esac
	local kver uptime_s disp_ok=0 sample_ts
	kver="$(uname -r 2>/dev/null)"
	uptime_s="$(awk '{print int($1)}' /proc/uptime 2>/dev/null)"
	sample_ts="$(date +%s 2>/dev/null || echo 0)"
	is_uint "$sample_ts" || sample_ts=0
	[ -d /sys/kernel/oplus_display ] && disp_ok=1

	local ko_match=0 script_active=0
	release_matches && ko_match=1
	supported && enabled "$MODDIR" && script_active=1
	# memcomp stats & boot compressor state
	memcomp_collect_status
	local mc_ok="$MC_OK" mc_algo="$MC_ALGO" mc_orig=0 mc_comp=0
	if [ "$mc_ok" -eq 1 ] && [ -r /sys/kernel/mm/memcomp/stat ]; then
		read -r mc_orig mc_comp _ < /sys/kernel/mm/memcomp/stat 2>/dev/null
	fi
	case "$mc_orig" in ''|*[!0-9]*) mc_orig=0 ;; esac
	case "$mc_comp" in ''|*[!0-9]*) mc_comp=0 ;; esac

	# battery & charging telemetry
	local soc vbat_uv batt_temp="" batt_temp_src="none" usb_online proto plc_st chg_status
	soc="$(rd /sys/class/power_supply/battery/capacity)"
	vbat_uv="$(rd /sys/class/power_supply/battery/voltage_now)"
	usb_online="$(rd /sys/class/power_supply/usb/online)"
	proto="$(rd /sys/class/oplus_chg/common/protocol_type)"
	plc_st="$(rd /sys/class/oplus_chg/common/plc)"
	chg_status="$(rd /sys/class/power_supply/battery/status)"
	is_uint "$soc" || soc=0
	is_uint "$vbat_uv" || vbat_uv=0
	is_uint "$usb_online" || usb_online=0
	is_uint "$proto" || proto=0
	[ -z "$plc_st" ] && plc_st="0"

	local vbat_mv="$vbat_uv"
	[ "$vbat_mv" -gt 20000 ] && vbat_mv=$((vbat_mv / 1000))
	local vbat_max_uv vbat_min_uv vbat1_mv vbat2_mv vdiff_mv
	vbat_max_uv="$(rd /sys/class/power_supply/battery/voltage_max)"
	vbat_min_uv="$(rd /sys/class/power_supply/battery/voltage_min)"
	is_uint "$vbat_max_uv" || vbat_max_uv="$vbat_uv"
	is_uint "$vbat_min_uv" || vbat_min_uv="$vbat_uv"
	vbat1_mv="$vbat_max_uv"
	vbat2_mv="$vbat_min_uv"
	[ "$vbat1_mv" -gt 20000 ] && vbat1_mv=$((vbat1_mv / 1000))
	[ "$vbat2_mv" -gt 20000 ] && vbat2_mv=$((vbat2_mv / 1000))
	vdiff_mv=$((vbat1_mv - vbat2_mv))
	[ "$vdiff_mv" -lt 0 ] && vdiff_mv=$(( -vdiff_mv ))

	local vbus_uv vbus_mv
	vbus_uv="$(rd /sys/class/power_supply/usb/voltage_now)"
	is_uint "$vbus_uv" || vbus_uv=0
	vbus_mv="$vbus_uv"
	[ "$vbus_mv" -gt 20000 ] && vbus_mv=$((vbus_mv / 1000))

	local ibat_ma
	ibat_ma="$(psy_batt_current_ma)"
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
	is_uint "$batt_fcc" || batt_fcc=0
	is_uint "$batt_rm" || batt_rm=0
	is_uint "$batt_soh" || batt_soh=0
	is_uint "$batt_cc" || batt_cc=0
	is_uint "$chip_soc" || chip_soc="$soc"
	is_uint "$design_cap" || design_cap=0
	is_uint "$batt_qmax" || batt_qmax=0
	# Fallback: oplus_monitor caches QMAX=0 after boot until first charger/BCC read;
	# reading bcc_parms queries ADSP directly (fields 4 & 5 = qmax_1 + qmax_2).
	if [ "$batt_qmax" -le 0 ] && [ -r /sys/class/oplus_chg/battery/bcc_parms ]; then
		local bcc_q
		bcc_q="$(awk -F',' 'NF>=5 { q = int($4) + int($5); if (q > 500 && q < 20000) print q }' /sys/class/oplus_chg/battery/bcc_parms 2>/dev/null)"
		case "$bcc_q" in ''|*[!0-9]*) ;; *) [ "$bcc_q" -gt 0 ] && batt_qmax="$bcc_q" ;; esac
	fi

	# Live temperature telemetry via single awk pass (HAL fallback only on full/manual overview)
	collect_temps_batch
	batt_temp="$T_BATT"; batt_temp_src="$T_BATT_SRC"
	local shell_temp="$T_SHELL" shell_temp_src="$T_SHELL_SRC"
	if [ -z "$shell_temp" ]; then
		if [ "$detail_mode" -eq 1 ]; then
			if shell_temp="$(read_skin_hal_deci)"; then
				shell_temp_src="skin_hal"
			else
				shell_temp=""
				shell_temp_src="none"
			fi
		else
			shell_temp_src="skipped_hal"
		fi
	fi
	local btb_temp="$T_BTB" btb_temp_src="$T_BTB_SRC"
	local hotspot_temp="$T_HOT" hotspot_temp_src="$T_HOT_SRC"

	local shutdown_mv=0
	if [ -r /proc/oplus-votable/GAUGE_SHUTDOWN_VOLTAGE/status ]; then
		shutdown_mv="$(awk -F'v=' '/effective=/{split($2,a,/[ \r\n]/); print a[1]; exit}' /proc/oplus-votable/GAUGE_SHUTDOWN_VOLTAGE/status 2>/dev/null)"
	fi
	case "$shutdown_mv" in ''|*[!0-9]*) shutdown_mv=0 ;; esac

	local cvchg_running=0 cvchg_ko=0 uvctl_ko=0 cv_conflict uv_conflict
	cv_conflict="$(conflict cvchg)"
	uv_conflict="$(conflict uvctl)"
	pgrep -f "^$CVCHG_DIR/bin/cvchg " >/dev/null 2>&1 && cvchg_running=1
	[ -d /sys/module/cvchg ] && cvchg_ko=1
	[ -d /sys/module/uvctl ] && uvctl_ko=1

	# PTShare telemetry
	local pt_ok=0 pt_auto=0 pt_vmas=0
	if [ -r /proc/sys/vm/ptshare_auto ]; then
		pt_ok=1
		pt_auto="$(rd /proc/sys/vm/ptshare_auto)"
		pt_vmas="$(rd /proc/sys/vm/ptshare_auto_vmas)"
		case "$pt_auto" in 0|1) ;; *) pt_auto=0 ;; esac
		case "$pt_vmas" in ''|*[!0-9]*) pt_vmas=0 ;; esac
	fi

	# WALT summary (configured profile vs live effective state) & on-demand Deep Sleep stats
	walt_collect_status
	local sjson="null"
	if [ "$detail_mode" -eq 1 ]; then
		sjson="$(deep_sleep_status_json)"
	fi

	printf '{"ok":true,"detail_included":%d,"sample_ts":%s,"kver":"%s","uptime_s":%s,"display_ok":%d,"expected_release":"%s","ko_release_match":%d,"script_active":%d,"memcomp":{"ok":%d,"algo":"%s","orig_bytes":%s,"comp_bytes":%s,"boot_compressor":"%s","boot_compressor_supported":%d,"boot_state":"%s","next_compressor":"%s","reboot_pending":%d},"ptshare":{"ok":%d,"auto":%d,"vmas":%s},"walt":{"configured":"%s","effective_state":"%s","available":%d,"matched":%d},"deep_sleep":%s,"battery":{"soc":%s,"chip_soc":%s,"real_soc_str":"%s","vbat_mv":%s,"vbat1_mv":%s,"vbat2_mv":%s,"vdiff_mv":%s,"vbus_mv":%s,"ibat_ma":%s,"power_mw":%s,"batt_temp_deci":%s,"batt_temp_src":"%s","shell_temp_deci":%s,"shell_temp_src":"%s","btb_temp_deci":%s,"btb_temp_src":"%s","hotspot_temp_deci":%s,"hotspot_temp_src":"%s","usb_online":%s,"proto":%s,"plc":"%s","status":"%s","qmax":%s,"fcc":%s,"rm":%s,"soh":%s,"cc":%s,"design_cap":%s,"shutdown_mv":%s,"type":"%s","manu_date":"%s"},"services":{"cvchg_running":%d,"cvchg_ko":%d,"uvctl_ko":%d,"cvchg_conflict":"%s","uvctl_conflict":"%s"}}\n' \
		"$detail_mode" "$sample_ts" "$(json_esc "$kver")" "${uptime_s:-0}" "$disp_ok" "$EXPECTED_RELEASE" "$ko_match" "$script_active" \
		"$mc_ok" "$(json_esc "$mc_algo")" "$mc_orig" "$mc_comp" "$(json_esc "$MC_BOOT_COMP")" "$MC_BOOT_SUPPORTED" "$(json_esc "$MC_BOOT_STATE")" "$(json_esc "$MC_NEXT_COMP")" "$MC_REBOOT_PENDING" \
		"$pt_ok" "$pt_auto" "$pt_vmas" \
		"$(json_esc "$WALT_MODE")" "$(json_esc "$WALT_EFF_STATE")" "$WALT_AVAIL" "$WALT_MATCH" \
		"$sjson" \
		"$soc" "$chip_soc" "$(json_esc "$bs_soc_centi")" "$vbat_mv" "$vbat1_mv" "$vbat2_mv" "$vdiff_mv" "$vbus_mv" "$ibat_ma" "$power_mw" \
		"$(json_int_or_null "$batt_temp")" "$(json_esc "$batt_temp_src")" \
		"$(json_int_or_null "$shell_temp")" "$(json_esc "$shell_temp_src")" \
		"$(json_int_or_null "$btb_temp")" "$(json_esc "$btb_temp_src")" \
		"$(json_int_or_null "$hotspot_temp")" "$(json_esc "$hotspot_temp_src")" \
		"$usb_online" "$proto" "$(json_esc "$plc_st")" "$(json_esc "$chg_status")" \
		"$batt_qmax" "$batt_fcc" "$batt_rm" "$batt_soh" "$batt_cc" "$design_cap" "$shutdown_mv" "$(json_esc "$batt_type")" "$(json_esc "$batt_manu")" \
		"$cvchg_running" "$cvchg_ko" "$uvctl_ko" "$cv_conflict" "$uv_conflict"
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
	read_settings "$THERMAL_CONF" THERMAL_ENABLE THERMAL_DISABLE_HORAE THERMAL_GAUGE_FAST THERMAL_SHELL_MC THERMAL_BOARD_MC
}

save_thermal_conf() {
	local tmp="$THERMAL_CONF.tmp.$$"
	rm -f "$tmp" 2>/dev/null
	if ! cat > "$tmp" 2>/dev/null <<EOF
THERMAL_ENABLE=$THERMAL_ENABLE
THERMAL_DISABLE_HORAE=$THERMAL_DISABLE_HORAE
THERMAL_GAUGE_FAST=$THERMAL_GAUGE_FAST
THERMAL_SHELL_MC=$THERMAL_SHELL_MC
THERMAL_BOARD_MC=$THERMAL_BOARD_MC
EOF
	then
		rm -f "$tmp" 2>/dev/null
		return 1
	fi
	chmod 0644 "$tmp" 2>/dev/null || true
	if ! mv -f "$tmp" "$THERMAL_CONF" 2>/dev/null; then
		rm -f "$tmp" 2>/dev/null
		return 1
	fi
	return 0
}

apply_thermal_zones() {
	local mode="$1" tz t err=0 touched=0 st_ok=0
	for tz in /sys/class/thermal/thermal_zone*; do
		[ -r "$tz/type" ] && [ -w "$tz/emul_temp" ] || continue
		t="$(cat "$tz/type" 2>/dev/null)"
		case "$t" in
			# SAFETY: Never mask usb-therm or batt-therm to preserve port & battery hardware protection
			pm8550_gpio03_usr|pm8550vs_g_tz|pm8550b_tz|pm8550vs_c_tz|pa-therm2-sys3|rear-tof-therm|cam-flash-therm|wlan-therm|xo-therm|oplus_thermal_ipa|board_temp|ap_ntc|ltepa_ntc|nrpa_ntc|wcn_temp)
				touched=1
				if [ "$mode" = "on" ]; then
					wr "$tz/emul_temp" "$THERMAL_BOARD_MC" || err=1
				else
					wr "$tz/emul_temp" 0 || err=1
				fi
				;;
			shell*)
				touched=1
				if [ "$mode" = "on" ]; then
					wr "$tz/emul_temp" "$THERMAL_SHELL_MC" || err=1
				else
					wr "$tz/emul_temp" 0 || err=1
				fi
				;;
		esac
	done
	if [ -w /proc/shell-temp ]; then
		local i
		touched=1
		for i in 0 1 2 3 4 5 6 7 8 9; do
			if [ "$mode" = "on" ]; then
				if printf '%d %d\n' "$i" "$THERMAL_BOARD_MC" > /proc/shell-temp 2>/dev/null; then
					st_ok=$((st_ok + 1))
				fi
			else
				if printf '%d 0\n' "$i" > /proc/shell-temp 2>/dev/null; then
					st_ok=$((st_ok + 1))
				fi
			fi
		done
		[ "$st_ok" -gt 0 ] || err=1
	fi
	if [ "$mode" = "on" ] && [ "$touched" -eq 0 ]; then
		return 1
	fi
	return "$err"
}

thermal_write_state() {
	local val="$1" state="$DATA_DIR/.thermal_active" tmp="$DATA_DIR/.thermal_active.tmp.$$"
	mkdir -p "$DATA_DIR" 2>/dev/null || return 1
	if ! printf '%s\n' "$val" > "$tmp" 2>/dev/null || ! mv -f "$tmp" "$state" 2>/dev/null; then
		rm -f "$tmp" 2>/dev/null
		return 1
	fi
	return 0
}

horae_set_enabled() {
	[ -n "$(getprop init.svc.horae 2>/dev/null)" ] || return 0
	case "$1" in
		0)
			setprop persist.sys.horae.enable 0 2>/dev/null || return 1
			stop horae 2>/dev/null || return 1
			;;
		1)
			setprop persist.sys.horae.enable 1 2>/dev/null || return 1
			start horae 2>/dev/null || return 1
			;;
		*) return 1 ;;
	esac
	return 0
}

cmd_thermal_apply() {
	load_thermal_conf
	local temp online state="$DATA_DIR/.thermal_active" tripped="$DATA_DIR/.thermal_tripped"
	temp="$(rd /sys/class/power_supply/battery/temp)"
	online="$(rd /sys/class/power_supply/usb/online)"
	# Missing telemetry fails closed. Resume only after cooling to 45 C.
	case "$temp" in ''|*[!0-9]*) temp=480 ;; esac
	if [ "$THERMAL_ENABLE" = 1 ] && [ "$online" = 1 ]; then
		if [ "$temp" -ge 480 ]; then
			mkdir -p "$DATA_DIR" && touch "$tripped"
		elif [ "$temp" -le 450 ]; then
			rm -f "$tripped"
		fi
		if [ "$temp" -lt 480 ] && [ ! -e "$tripped" ]; then
			local settings="$THERMAL_DISABLE_HORAE $THERMAL_GAUGE_FAST $THERMAL_BOARD_MC $THERMAL_SHELL_MC"
			local apply_err=0
			[ "$(rd "$state")" = "$settings" ] && return 0
			if ! thermal_write_state "pending"; then
				release_thermal || true
				return 1
			fi
			if ! apply_thermal_zones on; then
				apply_err=1
			fi
			if [ "$apply_err" -eq 0 ]; then
				if [ "$THERMAL_DISABLE_HORAE" = 1 ]; then
					horae_set_enabled 0 || apply_err=1
				else
					horae_set_enabled 1 || apply_err=1
				fi
			fi
			if [ "$apply_err" -eq 0 ]; then
				if [ "$THERMAL_GAUGE_FAST" = "1" ]; then
					vot_set GAUGE_UPDATE 1 1000 || apply_err=1
				elif [ -d /proc/oplus-votable/GAUGE_UPDATE ]; then
					vot_set GAUGE_UPDATE 0 0 || apply_err=1
				fi
			fi
			if [ "$apply_err" -ne 0 ]; then
				klog "thermal apply failed, rolling back to stock"
				release_thermal || true
				return 1
			fi
			if ! thermal_write_state "$settings"; then
				klog "thermal state commit failed, rolling back to stock"
				release_thermal || true
				return 1
			fi
			return 0
		fi
	else
		rm -f "$tripped"
	fi
	if [ -e "$state" ]; then
		release_thermal
		return $?
	fi
	# A disabled property can survive a reboot or removal of the state file.
	if { [ "$THERMAL_ENABLE" != 1 ] || [ "$THERMAL_DISABLE_HORAE" != 1 ]; } &&
		[ "$(getprop persist.sys.horae.enable 2>/dev/null)" = "0" ] &&
		[ -n "$(getprop init.svc.horae 2>/dev/null)" ]; then
		horae_set_enabled 1 || return 1
		klog "thermal: restored persist.sys.horae.enable=1 and started horae"
	fi
	return 0
}

release_thermal() {
	local state="$DATA_DIR/.thermal_active" err=0
	if [ -e "$state" ]; then
		apply_thermal_zones off || err=1
		horae_set_enabled 1 || err=1
		if [ -d /proc/oplus-votable/GAUGE_UPDATE ]; then
			vot_set GAUGE_UPDATE 0 0 || err=1
		fi
		if [ "$err" -eq 0 ]; then
			rm -f "$state" 2>/dev/null || err=1
		else
			thermal_write_state "release_pending" || true
			klog "thermal release incomplete, will retry"
		fi
	fi
	return "$err"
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
	save_thermal_conf || fail "写入温控配置失败"
	cmd_thermal_apply || fail "应用温控设置失败"
	klog "thermal relax updated: enable=$THERMAL_ENABLE horae_off=$THERMAL_DISABLE_HORAE gauge_fast=$THERMAL_GAUGE_FAST"
	cmd_thermal_get
}

cmd_thermal_reset() {
	load_thermal_defaults
	if [ ! -e "$DATA_DIR/.thermal_active" ]; then
		horae_set_enabled 1 || true
	fi
	if ! save_thermal_conf; then
		rm -f "$DATA_DIR/.thermal_tripped" 2>/dev/null
		release_thermal || true
		fail "写入温控默认配置失败"
	fi
	cmd_thermal_apply || fail "恢复原厂温控失败"
	klog "thermal relax reset to stock"
	cmd_thermal_get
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
		case "$id" in ''|*[!0-9_]*) continue ;; esac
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

	local online soc fcc rm ibat_ma eta_min=-1
	online="$(rd /sys/class/power_supply/usb/online)"
	soc="$(rd /sys/class/power_supply/battery/capacity)"
	fcc="$(rd /sys/class/oplus_chg/battery/battery_fcc)"
	rm="$(rd /sys/class/oplus_chg/battery/battery_rm)"
	is_uint "$online" || online=0
	is_uint "$soc" || soc=0
	if ! is_uint "$fcc" || [ "$fcc" -le 0 ]; then
		fcc=5800
	fi
	is_uint "$rm" || rm=$((fcc * soc / 100))
	ibat_ma="$(psy_batt_current_ma)"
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
	local out="/sdcard/Download/bushi_charge_${req}.csv"
	{
		echo "timestamp,time,soc_pct,power_w,vbat_mv,ibat_ma,batt_temp_c,protocol_id"
		awk -F',' 'NF>=6 && $1 ~ /^[0-9]+$/ {
			cmd = "date -d @" $1 " +\"%Y-%m-%d %H:%M:%S\" 2>/dev/null"
			cmd | getline tstr
			close(cmd)
			if (tstr == "") tstr = $1
			bt = $6 + 0
			bt_s = (bt >= -200 && bt <= 1000) ? sprintf("%.1f", bt / 10) : ""
			printf "%s,%s,%s,%.1f,%s,%s,%s,%s\n", $1, tstr, $2, ($3+0)/10, $4, $5, bt_s, ($7 ? $7 : 0)
		}' "$target"
	} > "$out" 2>/dev/null || { echo '{"ok":false,"error":"write failed"}'; return 1; }
	klog "exported charge session to $out"
	printf '{"ok":true,"path":"%s"}\n' "$(json_esc "$out")"
}

cmd_logs_export() {
	mkdir -p /sdcard/Download 2>/dev/null || true
	local out="/sdcard/Download/bushi_log_$(date '+%Y%m%d_%H%M%S' 2>/dev/null).txt"
	if [ -r "$LOG_FILE" ]; then
		cp -f "$LOG_FILE" "$out" 2>/dev/null || { echo '{"ok":false,"error":"write failed"}'; return 1; }
	else
		echo "(empty)" > "$out" 2>/dev/null
	fi
	printf '{"ok":true,"path":"%s"}\n' "$(json_esc "$out")"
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


fail() {
	printf '{"ok":false,"error":"%s"}\n' "$(json_esc "$1")"
	exit 1
}

require_driver() {
	local other
	release_matches || fail "内核版本不匹配，快充/解容需要 $EXPECTED_RELEASE"
	supported && enabled "$MODDIR" || fail "请在 PJZ110 的 7.3 内核上启用模块"
	if other="$(conflict "$1")"; then
		fail "请先停用 $other 并重启"
	fi
}

CMD="$1"
shift || exit 1
case "$CMD" in
	apply_tuning|tuning_set|tuning_reset|walt_set|memcomp_set|thermal_set|thermal_apply|svooc_set|svooc_daemon)
		supported && enabled "$MODDIR" || fail "仅支持 PJZ110 的 7.3 内核" ;;
esac

case "$CMD" in
	overview) cmd_overview "$@" ;;
	tuning_get) cmd_tuning_get ;;
	tuning_set) cmd_tuning_set "$@" ;;
	tuning_reset) cmd_tuning_reset ;;
	walt_get) cmd_walt_get ;;
	walt_set) cmd_walt_set "$@" ;;
	sleep_get) cmd_sleep_get ;;
	memcomp_get) cmd_memcomp_get ;;
	memcomp_set) cmd_memcomp_set "$@" ;;
	apply_tuning) apply_tuning ;;
	thermal_get) cmd_thermal_get ;;
	thermal_set) cmd_thermal_set "$@" ;;
	thermal_apply) cmd_thermal_apply ;;
	thermal_reset) cmd_thermal_reset ;;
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
	cvchg_toggle)
		case "$1" in
			0)
				touch "$MODDIR/.cvchg_disabled"
				companion cvchg webui clear_forces >/dev/null 2>&1 || true
				pkill -f "^$CVCHG_DIR/bin/cvchg " 2>/dev/null || true
				;;
			1)
				require_driver cvchg
				[ -x "$CVCHG_DIR/bin/cvchg" ] || fail "cvchg binary missing"
				rm -f "$MODDIR/.cvchg_disabled"
				companion cvchg service >/dev/null 2>&1 &
				;;
			*) fail "invalid toggle" ;;
		esac
		klog "cvchg enabled=$1"
		printf '{"ok":true,"enabled":%s}\n' "$1"
		;;
	cvchg_enabled)
		if [ -f "$MODDIR/.cvchg_disabled" ]; then
			echo '{"ok":true,"enabled":0}'
		else
			echo '{"ok":true,"enabled":1}'
		fi
		;;
	cvchg)
		case "$1" in
			status|clear_forces) ;;
			recon) companion cvchg recon; exit $? ;;
			set_conf|restart_service) require_driver cvchg ;;
			*) fail "unknown cvchg command" ;;
		esac
		companion cvchg webui "$@"
		;;
	uvctl)
		case "$1" in
			status|recon) ;;
			save) require_driver uvctl ;;
			restore) ;;
			*) fail "unknown uvctl command" ;;
		esac
		companion uvctl webui "$@" || exit 1
		case "$1" in
			save) rm -f "$MODDIR/.uvctl_disabled" ;;
			restore) touch "$MODDIR/.uvctl_disabled" ;;
		esac
		;;
	*) fail "unknown command" ;;
esac
