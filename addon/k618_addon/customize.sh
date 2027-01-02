#!/system/bin/sh

is_zh() {
	local loc prop
	for prop in persist.sys.locale persist.sys.language ro.product.locale ro.product.locale.language; do
		loc="$(getprop "$prop" 2>/dev/null)"
		[ -n "$loc" ] || continue
		case "$loc" in
			zh*|ZH*) return 0 ;;
			*) return 1 ;;
		esac
	done
	return 1
}

has_metamodule() {
	local d
	[ -d /data/adb/metamodule ] && return 0
	for d in /data/adb/modules/*; do
		[ -f "$d/module.prop" ] || continue
		[ -f "$d/disable" ] && continue
		[ -f "$d/remove" ] && continue
		if grep -qiE 'metamodule|meta-overlayfs|magic_mount|nomount|mountify' "$d/module.prop" 2>/dev/null; then
			return 0
		fi
	done
	return 1
}

if is_zh; then
	ui_print "****************************************"
	ui_print "  6.18/7.3 内核附加模块 v4.2"
	ui_print "  基础调优 + 恒压快充 + 电池解容 + WebUI"
	ui_print "  鸣谢：palazik、walunt236、UserCrazyLove、firelzrd、nakixii、aapplle"
	ui_print "****************************************"
	ui_print "! 提示：本内核已内置 memcomp 零拷贝内存压缩，与原厂 UFS"
	ui_print "!「内存拓展」互斥（系统设置中该开关无法开启属正常设计），"
	ui_print "! 可在 WebUI -> 内存与存储 中调节压缩占比替代。"
	sed -i "s|^name=.*|name=6.18/7.3 内核附加模块|" "$MODPATH/module.prop"
	sed -i "s|^description=.*|description=[等待重启] 为6.18/7.3提供基础配置、快充/解容与WebUI面板。鸣谢：palazik、walunt236、UserCrazyLove、firelzrd、nakixii、aapplle。|" "$MODPATH/module.prop"
else
	ui_print "****************************************"
	ui_print "  6.18/7.3 Kernel Add-on Module v4.2"
	ui_print "  Tuning + CV Charging + Battery Unlock + WebUI"
	ui_print "  Credits: palazik, walunt236, UserCrazyLove, firelzrd, nakixii, aapplle"
	ui_print "****************************************"
	ui_print "! Note: Built-in memcomp replaces Oplus UFS RAM Expansion"
	ui_print "! (the system RAM Expansion toggle being unavailable is expected);"
	ui_print "! adjust compression ratio in WebUI -> Memory & Storage instead."
	sed -i "s|^name=.*|name=6.18/7.3 Kernel Add-on Module|" "$MODPATH/module.prop"
	sed -i "s|^description=.*|description=[Reboot required] Basic config, charging/battery unlock & WebUI for 6.18/7.3. Credits: palazik, walunt236, UserCrazyLove, firelzrd, nakixii, aapplle.|" "$MODPATH/module.prop"
fi

# Detect KernelSU metamodule
if [ -n "$KSU" ] || [ -d /data/adb/ksu ]; then
	if ! has_metamodule; then
		if is_zh; then
			ui_print "! 提示：未检测到已启用的 KernelSU 元模块（如 meta-overlayfs / nomount）。"
			ui_print "! 建议安装元模块以确保完整挂载支持。"
		else
			ui_print "! Note: No enabled KernelSU metamodule detected (e.g. meta-overlayfs / nomount)."
			ui_print "! Installing a metamodule is recommended for full mount support."
		fi
	fi
fi

# Preserve user configurations, charge history and logs across upgrades
OLD_MOD="/data/adb/modules/k618_kernel_tuning"
HAS_PREV_CFG=0
if [ -d "$OLD_MOD" ]; then
	for f in k618_tuning.conf k618_svooc.conf k618_thermal.conf k618_swap.conf k618_hmbird.conf k618_hmbird_apps.conf .cvchg_disabled .uvctl_disabled; do
		if [ -f "$OLD_MOD/$f" ]; then
			cp -af "$OLD_MOD/$f" "$MODPATH/$f"
			HAS_PREV_CFG=1
		fi
	done
	if [ -d "$OLD_MOD/data" ]; then
		mkdir -p "$MODPATH/data"
		cp -af "$OLD_MOD/data/." "$MODPATH/data/"
		rm -rf "$MODPATH/data/data"
	fi
	if [ -f "$OLD_MOD/cvchg/cvchg.conf" ]; then
		cp -af "$OLD_MOD/cvchg/cvchg.conf" "$MODPATH/cvchg/cvchg.conf"
		HAS_PREV_CFG=1
	fi
	[ -d "$OLD_MOD/cvchg/logs" ] && cp -af "$OLD_MOD/cvchg/logs" "$MODPATH/cvchg/logs"
	if [ -f "$OLD_MOD/uvctl/uvctl.conf" ]; then
		cp -af "$OLD_MOD/uvctl/uvctl.conf" "$MODPATH/uvctl/uvctl.conf"
		HAS_PREV_CFG=1
	fi
	[ -f "$OLD_MOD/uvctl/state.conf" ] && cp -af "$OLD_MOD/uvctl/state.conf" "$MODPATH/uvctl/state.conf"
	[ -d "$OLD_MOD/uvctl/logs" ] && cp -af "$OLD_MOD/uvctl/logs" "$MODPATH/uvctl/logs"
fi

# Permissions
set_perm_recursive "$MODPATH" 0 0 0755 0644
set_perm "$MODPATH/service.sh" 0 0 0755
set_perm "$MODPATH/post-fs-data.sh" 0 0 0755
set_perm "$MODPATH/uninstall.sh" 0 0 0755
[ -f "$MODPATH/bin/k618_ctl.sh" ] && set_perm "$MODPATH/bin/k618_ctl.sh" 0 0 0755
[ -f "$MODPATH/bin/k618_wakeup" ] && set_perm "$MODPATH/bin/k618_wakeup" 0 0 0755
[ -f "$MODPATH/bin/k618_tuner" ] && set_perm "$MODPATH/bin/k618_tuner" 0 0 0755
[ -f "$MODPATH/cvchg/bin/cvchg" ] && set_perm "$MODPATH/cvchg/bin/cvchg" 0 0 0755
[ -f "$MODPATH/uvctl/bin/uvctl" ] && set_perm "$MODPATH/uvctl/bin/uvctl" 0 0 0755

# Ensure guard scripts and modprobe wrapper are executable
for f in "$MODPATH/bin/"*.sh "$MODPATH/system/vendor/bin/modprobe"; do
	[ -f "$f" ] && set_perm "$f" 0 0 0755 u:object_r:vendor_file:s0
done

# Private HMBird II SELinux labels (only when bundled in local personal edition)
if [ -f "$MODPATH/system/system_ext/lib64/libhmbirdm.so" ]; then
	set_perm "$MODPATH/system/system_ext/lib64/libhmbirdm.so" 0 0 0644 u:object_r:system_lib_file:s0
fi
for xml in "$MODPATH/my_product/etc/sys_hummingbird_scene_config.xml" \
           "$MODPATH/my_product/etc/sys_hummingbird_scene_config_23821.xml" \
           "$MODPATH/my_product/etc/sys_hummingbird_scene_config_23893.xml"; do
	[ -f "$xml" ] && set_perm "$xml" 0 0 0644 u:object_r:system_file:s0
done

# Initialize default cvchg.conf if missing
if [ -x "$MODPATH/cvchg/bin/cvchg" ] && [ ! -f "$MODPATH/cvchg/cvchg.conf" ]; then
	MODDIR="$MODPATH/cvchg" "$MODPATH/cvchg/bin/cvchg" init-conf >/dev/null 2>&1 || true
fi

# Interactive volume-key feature selector (8s timeout -> safe default)
# Streams one getevent -lq session through a FIFO with an exact 8s watchdog.
vol_choose() {
	local def="$1"
	if [ "${K618_NONINTERACTIVE:-0}" = "1" ]; then
		echo "$def"
		return 0
	fi
	if [ -x "$MODPATH/bin/k618_wakeup" ]; then
		local r
		r="$("$MODPATH/bin/k618_wakeup" --vol-choose "$def" 8 2>/dev/null)" && [ -n "$r" ] && {
			echo "$r"
			return 0
		}
	fi
	if ! command -v getevent >/dev/null 2>&1; then
		echo "$def"
		return 0
	fi
	local fifo="" ev ge_pid="" wd_pid="" result="$def" d cand
	for d in "${TMPDIR:-}" /dev /data/local/tmp "${MODPATH:-}" /tmp; do
		[ -n "$d" ] || continue
		[ -d "$d" ] || continue
		cand="$d/k618_getevent.$$"
		rm -f "$cand" 2>/dev/null
		if mkfifo "$cand" 2>/dev/null; then
			fifo="$cand"
			break
		fi
	done
	if [ -z "$fifo" ]; then
		echo "$def"
		return 0
	fi
	trap 'kill "$ge_pid" 2>/dev/null; kill "$wd_pid" 2>/dev/null; rm -f "$fifo" 2>/dev/null; exit 130' INT TERM HUP
	getevent -lq > "$fifo" 2>/dev/null &
	ge_pid=$!
	(
		_wd_sleep=""
		trap 'kill "$_wd_sleep" 2>/dev/null; exit 0' TERM INT
		sleep 8 >/dev/null 2>&1 &
		_wd_sleep=$!
		wait "$_wd_sleep" 2>/dev/null
		kill "$ge_pid" 2>/dev/null
		sleep 0.2 >/dev/null 2>&1 &
		_wd_sleep=$!
		wait "$_wd_sleep" 2>/dev/null
		kill -9 "$ge_pid" 2>/dev/null
	) >/dev/null 2>&1 &
	wd_pid=$!
	while IFS= read -r ev; do
		case "$ev" in
			*KEY_VOLUMEUP*DOWN*)
				result=1
				break
				;;
			*KEY_VOLUMEDOWN*DOWN*)
				result=0
				break
				;;
		esac
	done < "$fifo"
	[ -n "$ge_pid" ] && kill "$ge_pid" 2>/dev/null
	[ -n "$wd_pid" ] && kill "$wd_pid" 2>/dev/null
	sleep 0.1 >/dev/null 2>&1 || true
	[ -n "$ge_pid" ] && kill -9 "$ge_pid" 2>/dev/null
	[ -n "$wd_pid" ] && kill -9 "$wd_pid" 2>/dev/null
	[ -n "$ge_pid" ] && wait "$ge_pid" 2>/dev/null
	[ -n "$wd_pid" ] && wait "$wd_pid" 2>/dev/null
	rm -f "$fifo" 2>/dev/null
	trap - INT TERM HUP
	echo "$result"
	return 0
}

KEEP_PREV=0
if [ "$HAS_PREV_CFG" = "1" ]; then
	PREV_CV="开"; PREV_CV_EN="ON"
	[ -f "$MODPATH/.cvchg_disabled" ] && PREV_CV="关" && PREV_CV_EN="OFF"
	PREV_UV="开"; PREV_UV_EN="ON"
	[ -f "$MODPATH/.uvctl_disabled" ] && PREV_UV="关" && PREV_UV_EN="OFF"
	PREV_TH_VAL="$(sed -n 's/^THERMAL_ENABLE=//p' "$MODPATH/k618_thermal.conf" 2>/dev/null | head -n1)"
	if [ "$PREV_TH_VAL" = "1" ]; then
		PREV_TH="开"; PREV_TH_EN="ON"
	else
		PREV_TH="关"; PREV_TH_EN="OFF"
	fi
	if is_zh; then
		ui_print "----------------------------------------"
		ui_print "- 检测到上次已有配置（快充：${PREV_CV} | 解容：${PREV_UV} | 温控放宽：${PREV_TH}）"
		ui_print "- 是否延续上次配置？（8 秒未按键自动延续）"
		ui_print "  音量+ = 延续上次配置（默认推荐） | 音量- = 重新选择"
	else
		ui_print "----------------------------------------"
		ui_print "- Existing config found (FastChg: ${PREV_CV_EN} | Unlock: ${PREV_UV_EN} | Thermal: ${PREV_TH_EN})"
		ui_print "- Keep previous configuration? (8s timeout keeps existing)"
		ui_print "  Vol+ = Keep previous (default) | Vol- = Reconfigure"
	fi
	KEEP_PREV="$(vol_choose 1)"
	if [ "$KEEP_PREV" = "1" ]; then
		is_zh && ui_print "  -> 已选择：延续上次配置，跳过后续选项" || ui_print "  -> Selected: Keep previous configuration"
		ui_print "----------------------------------------"
	else
		is_zh && ui_print "  -> 已选择：重新配置各项功能开关" || ui_print "  -> Selected: Reconfigure feature toggles"
	fi
fi

if [ "$KEEP_PREV" != "1" ]; then
if is_zh; then
	ui_print "----------------------------------------"
	ui_print "- 功能开关选择（8 秒未按键自动使用推荐默认，安装后均可在 WebUI 随时修改）"
	ui_print ""
	ui_print "[1/3] 是否启用「恒压快充控制（UFCS / PPS）」？"
	ui_print "  音量+ = 开启（默认推荐） | 音量- = 关闭"
else
	ui_print "----------------------------------------"
	ui_print "- Feature toggles (8s timeout uses default; all changeable anytime in WebUI)"
	ui_print ""
	ui_print "[1/3] Enable Fast Charge Controller (UFCS / PPS)?"
	ui_print "  Vol+ = Enable (default) | Vol- = Disable"
fi
CH_CV="$(vol_choose 1)"
if [ "$CH_CV" = "1" ]; then
	rm -f "$MODPATH/.cvchg_disabled"
	is_zh && ui_print "  -> 已选择：开启恒压快充控制" || ui_print "  -> Selected: Enable Fast Charge Controller"
else
	touch "$MODPATH/.cvchg_disabled"
	is_zh && ui_print "  -> 已选择：关闭恒压快充控制" || ui_print "  -> Selected: Disable Fast Charge Controller"
fi

if is_zh; then
	ui_print ""
	ui_print "[2/3] 是否启用「电池解容（硅碳电池关机电压解锁）」？"
	ui_print "  音量+ = 开启（默认推荐） | 音量- = 关闭"
else
	ui_print ""
	ui_print "[2/3] Enable Battery Cutoff Unlock?"
	ui_print "  Vol+ = Enable (default) | Vol- = Disable"
fi
CH_UV="$(vol_choose 1)"
if [ "$CH_UV" = "1" ]; then
	rm -f "$MODPATH/.uvctl_disabled"
	is_zh && ui_print "  -> 已选择：开启电池解容" || ui_print "  -> Selected: Enable Battery Unlock"
else
	touch "$MODPATH/.uvctl_disabled"
	is_zh && ui_print "  -> 已选择：关闭电池解容" || ui_print "  -> Selected: Disable Battery Unlock"
fi

if is_zh; then
	ui_print ""
	ui_print "[3/3] 是否启用「温控放宽」（保留电池与 USB-C 过热保护）？"
	ui_print "  音量+ = 开启 | 音量- = 关闭（默认）"
else
	ui_print ""
	ui_print "[3/3] Enable Thermal Relax (preserves battery & USB-C protection)?"
	ui_print "  Vol+ = Enable | Vol- = Disable (default)"
fi
CH_TH="$(vol_choose 0)"
cat > "$MODPATH/k618_thermal.conf" <<EOF
THERMAL_ENABLE=$CH_TH
THERMAL_DISABLE_HORAE=1
THERMAL_GAUGE_FAST=1
THERMAL_SHELL_MC=33000
THERMAL_BOARD_MC=29500
EOF
if [ "$CH_TH" = "1" ]; then
	is_zh && ui_print "  -> 已选择：开启温控放宽" || ui_print "  -> Selected: Enable Thermal Relax"
else
	is_zh && ui_print "  -> 已选择：关闭温控放宽（保持原厂）" || ui_print "  -> Selected: Disable Thermal Relax (stock)"
fi
ui_print "----------------------------------------"
fi

if is_zh; then
	ui_print "- 安装完成，请重启手机生效（重启后可在 KernelSU 中打开 WebUI）。"
else
	ui_print "- Installation complete. Reboot to apply, then open WebUI in KernelSU."
fi
