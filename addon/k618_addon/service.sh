#!/system/bin/sh
# 6.18 Kernel Add-on Module (Open-Source Edition)
# Basic configuration and VM/memcomp optimization for Linux 6.18 on OnePlus 13.
# Credits: palazik, walunt236, nakixii.

MODDIR="${0%/*}"
PROP="$MODDIR/module.prop"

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
	[ -f "$PROP" ] || return
	if is_zh; then
		sed -i "s/^name=.*/name=6.18内核附加模块/" "$PROP"
		sed -i "s|^description=.*|description=[${zh_tag}] 为6.18提供基础配置和优化。鸣谢：palazik、walunt236、nakixii。|" "$PROP"
	else
		sed -i "s/^name=.*/name=6.18 Kernel Add-on Module/" "$PROP"
		sed -i "s|^description=.*|description=[${en_tag}] Basic configuration and optimization for 6.18 kernel. Credits: palazik, walunt236, nakixii.|" "$PROP"
	fi
}

w() {
	[ -w "$1" ] && printf '%s' "$2" > "$1" 2>/dev/null
}

apply_tuning() {
	local ok=0
	if [ -d /sys/kernel/mm/memcomp ]; then
		w /sys/kernel/mm/memcomp/kswapd_swappiness 80 && ok=1
		w /sys/kernel/mm/memcomp/direct_swappiness 40
		w /sys/kernel/mm/memcomp/max_comp_pct 55
		w /sys/kernel/mm/memcomp/recomp 0
		w /sys/kernel/mm/memcomp/recomp_dict 0
		w /sys/kernel/mm/memcomp/dedup 0
	else
		w /proc/sys/vm/swappiness 80 && ok=1
		w /proc/sys/vm/page-cluster 0
	fi

	w /proc/sys/vm/watermark_scale_factor 50 && ok=1
	w /proc/sys/vm/vfs_cache_pressure 60
	w /proc/sys/vm/dirty_ratio 20
	w /proc/sys/vm/dirty_background_ratio 5
	w /proc/sys/vm/dirty_expire_centisecs 1500
	w /proc/sys/vm/dirty_writeback_centisecs 500
	w /proc/sys/vm/compaction_proactiveness 0

	return $((1 - ok))
}

while [ "$(getprop sys.boot_completed 2>/dev/null)" != "1" ]; do
	sleep 2
done

KVER="$(uname -r 2>/dev/null)"
case "$KVER" in
	6.18.*)
		if apply_tuning; then
			sleep 15
			apply_tuning
			set_status "运行正常" "Running"
		else
			set_status "运行异常：参数写入失败" "Error: failed to apply sysctl"
		fi
		;;
	*)
		set_status "未生效：当前非6.18内核 ($KVER)" "Inactive: not on 6.18 kernel ($KVER)"
		;;
esac
