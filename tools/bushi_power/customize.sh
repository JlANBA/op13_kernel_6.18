#!/system/bin/sh
SKIPUNZIP=0
[ "$BOOTMODE" = true ] && [ "$MODPATH" = /data/adb/modules_update/bushi_power ] ||
    abort "! 请在 Android 中用 KernelSU 安装"
[ "$(getprop ro.product.model)" = PJZ110 ] || abort "! 仅支持 PJZ110"
[ "$(cat /proc/sys/kernel/osrelease)" = @RELEASE@ ] || abort "! 请先启动 @RELEASE@"
[ "$(uname -m)" = aarch64 ] || abort "! 仅支持 ARM64"

bp_live=/data/adb/modules
bp_next=/data/adb/modules_update
bp_old=$bp_live/bushi_power
[ ! -L "$bp_old" ] || abort "! 合并版目录异常"
for bp_m in cvchg uvctl uv2800; do
    [ ! -e "$bp_next/$bp_m" ] || abort "! $bp_m 有待生效的更新，请重启后再安装"
done
[ ! -e "$bp_live/uv2800" ] || abort "! 请先恢复原厂并卸载 uv2800，重启后再安装"
[ ! -e /data/adb/.uvctl_pending_restore ] || abort "! 检测到电量计待恢复，请先完成恢复"
[ ! -f "$bp_old/update" ] || abort "! 合并版已有待应用更新，请重启后再试"

# Copy only the two components' data. Never run an old script or import an old driver.
bp_copy() {
    [ ! -L "$1" ] && [ -f "$1" ] && cp -f "$1" "$2" && cmp -s "$1" "$2" ||
        abort "! 无法完整迁移 $1，原模块未修改"
}
bp_data() {
    local part="$1" src="$2" dst="$MODPATH/$1" item
    [ ! -L "$src" ] && [ -d "$src" ] || abort "! 旧模块路径异常 $src"
    bp_copy "$src/$part.conf" "$dst/$part.conf"
    if [ "$part" = uvctl ]; then
        for item in state.conf devicepolicy.orig.xml; do
            if [ -e "$src/$item" ] || [ -L "$src/$item" ]; then
                bp_copy "$src/$item" "$dst/$item"
            fi
        done
        if grep -Eiq '^[[:space:]]*MODE[[:space:]]*=[[:space:]]*(b|deep|deep_calib|calib)([[:space:]#]|$)' "$dst/uvctl.conf" ||
           grep -Eiq '^(HW_DIRTY=(1|true|on|yes)|ACTIVE_MODE=b)([[:space:]#]|$)' "$dst/state.conf" 2>/dev/null; then
            abort "! 请在电量充足时先恢复原厂，确认 HW_DIRTY=0 并切回 A1 后重试"
        fi
        if grep -q '^POLICY_ORIG=existed' "$dst/state.conf" 2>/dev/null; then
            [ -s "$dst/devicepolicy.orig.xml" ] || abort "! 原厂策略备份缺失，请先检查旧模块"
        fi
    fi
    if [ -d "$src/logs" ]; then
        [ ! -L "$src/logs" ] && [ -z "$(find "$src/logs" -type l -print -quit)" ] ||
            abort "! 日志目录含符号链接，请检查"
        mkdir -p "$dst/logs" && cp -a "$src/logs/." "$dst/logs/" || abort "! 历史记录复制失败"
        # Do not import locks, thermal state, crash guards, pids or temporary files.
        rm -rf "$dst/logs"/.[!.]* "$dst/logs"/..?* || abort "! 运行缓存清理失败"
    fi
    ui_print "- 已迁移 $src 的设置及历史记录"
}

for bp_m in cvchg uvctl; do
    bp_dir=$MODPATH/$bp_m
    set_perm_recursive "$bp_dir/bin" 0 0 0755 0755
    set_perm "$bp_dir/bin/$bp_m.ko" 0 0 0644
    if [ -d "$bp_old/$bp_m" ]; then
        bp_data "$bp_m" "$bp_old/$bp_m"
    elif [ -e "$bp_live/$bp_m" ]; then
        bp_data "$bp_m" "$bp_live/$bp_m"
    elif [ "$bp_m" = cvchg ]; then
        MODDIR="$bp_dir" "$bp_dir/bin/cvchg" init-conf || abort "! 无法生成充电配置"
    else
        ui_print "- @NOTICE@"
    fi
    set_perm "$bp_dir/$bp_m.conf" 0 0 0600
done
for bp_file in state.conf devicepolicy.orig.xml; do
    if [ -f "$MODPATH/uvctl/$bp_file" ]; then
        set_perm "$MODPATH/uvctl/$bp_file" 0 0 0600
    fi
done

bp_cv=$MODPATH/cvchg
if grep -q '^CAP_MAX=' "$bp_cv/cvchg.conf" && ! grep -q '^UFCS_CAP_MAX=' "$bp_cv/cvchg.conf"; then
    sed -i 's/^CAP_MAX=/UFCS_CAP_MAX=/' "$bp_cv/cvchg.conf" || abort "! 充电配置迁移失败"
fi
MODDIR="$bp_cv" "$bp_cv/bin/cvchg" check-platform || abort "! 充电平台校验失败"
MODDIR="$bp_cv" "$bp_cv/bin/cvchg" check-conf || abort "! 充电配置校验失败，请检查旧配置"
for bp_script in service.sh post-fs-data.sh late-load.sh uninstall.sh; do
    set_perm "$MODPATH/$bp_script" 0 0 0755
done
if [ -d "$bp_live/cvchg" ] || [ -d "$bp_live/uvctl" ]; then
    ui_print "! 安装成功后，先在 KernelSU 标记卸载旧 cvchg、uvctl，再一起重启"
    ui_print "! 旧模块仍启用时合并版暂停运行，不会自动删除原模块"
fi
ui_print "- bushi.love 电池管理已就绪，重启后生效"
