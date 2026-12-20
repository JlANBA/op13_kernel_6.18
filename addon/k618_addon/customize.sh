#!/system/bin/sh

is_zh() {
	local loc
	loc="$(getprop persist.sys.locale 2>/dev/null)"
	[ -z "$loc" ] && loc="$(getprop ro.product.locale 2>/dev/null)"
	case "$loc" in
		zh*|ZH*) return 0 ;;
		*) return 1 ;;
	esac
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
	ui_print "  6.18内核附加模块 v3.0"
	ui_print "  基础调优 + 恒压快充 + 电池解容 + WebUI"
	ui_print "  鸣谢：palazik、walunt236、nakixii、aapplle"
	ui_print "****************************************"
	sed -i "s/^name=.*/name=6.18内核附加模块/" "$MODPATH/module.prop"
	sed -i "s|^description=.*|description=[等待重启] 为6.18提供基础配置、快充/解容与WebUI面板。鸣谢：palazik、walunt236、nakixii、aapplle。|" "$MODPATH/module.prop"
else
	ui_print "****************************************"
	ui_print "  6.18 Kernel Add-on Module v3.0"
	ui_print "  Tuning + CV Charging + Battery Unlock + WebUI"
	ui_print "  Credits: palazik, walunt236, nakixii, aapplle"
	ui_print "****************************************"
	sed -i "s/^name=.*/name=6.18 Kernel Add-on Module/" "$MODPATH/module.prop"
	sed -i "s|^description=.*|description=[Reboot required] Basic config, charging/battery unlock & WebUI for 6.18. Credits: palazik, walunt236, nakixii, aapplle.|" "$MODPATH/module.prop"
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

# Preserve user configurations and logs across upgrades
OLD_MOD="/data/adb/modules/k618_kernel_tuning"
if [ -d "$OLD_MOD" ]; then
	for f in k618_tuning.conf k618_svooc.conf; do
		[ -f "$OLD_MOD/$f" ] && cp -af "$OLD_MOD/$f" "$MODPATH/$f"
	done
	[ -f "$OLD_MOD/cvchg/cvchg.conf" ] && cp -af "$OLD_MOD/cvchg/cvchg.conf" "$MODPATH/cvchg/cvchg.conf"
	[ -d "$OLD_MOD/cvchg/logs" ] && cp -af "$OLD_MOD/cvchg/logs" "$MODPATH/cvchg/logs"
	[ -f "$OLD_MOD/uvctl/uvctl.conf" ] && cp -af "$OLD_MOD/uvctl/uvctl.conf" "$MODPATH/uvctl/uvctl.conf"
	[ -f "$OLD_MOD/uvctl/state.conf" ] && cp -af "$OLD_MOD/uvctl/state.conf" "$MODPATH/uvctl/state.conf"
	[ -d "$OLD_MOD/uvctl/logs" ] && cp -af "$OLD_MOD/uvctl/logs" "$MODPATH/uvctl/logs"
fi

# Permissions
set_perm_recursive "$MODPATH" 0 0 0755 0644
set_perm "$MODPATH/service.sh" 0 0 0755
set_perm "$MODPATH/post-fs-data.sh" 0 0 0755
set_perm "$MODPATH/uninstall.sh" 0 0 0755
[ -f "$MODPATH/bin/k618_ctl.sh" ] && set_perm "$MODPATH/bin/k618_ctl.sh" 0 0 0755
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

if is_zh; then
	ui_print "- 安装完成，请重启手机生效（重启后可在 KernelSU 中打开 WebUI）。"
else
	ui_print "- Installation complete. Reboot to apply, then open WebUI in KernelSU."
fi
