#!/system/bin/sh
SKIPUNZIP=0
ui_print "- bushi.love 7.3 综合模块 v1.0.0-bushi"
[ "$(getprop ro.product.model)" = PJZ110 ] || abort "! 仅支持一加 13 PJZ110"
case "$(uname -r)" in
    '@RELEASE@') ;;
    7.3.*) ui_print "! 调优可用，快充/解容暂停至启动 @RELEASE@" ;;
    *) abort "! 请先启动 7.3 内核" ;;
esac

live=/data/adb/modules
old="$live/bushi_addon"
[ "$old" != "$MODPATH" ] && [ ! -L "$old" ] && [ ! -L "$live/bushi_power" ] ||
    abort "! 模块路径异常"
[ ! -e /data/adb/.uvctl_pending_restore ] || abort "! 请先完成电量计恢复"
[ -d /data/adb/metamodule ] || ui_print "- KernelSU 挂载 vendor/bin/modprobe 需要启用元模块"

# Copy data only. Never run scripts from the previous installation.
copy_file() {
    [ ! -L "$1" ] && [ -f "$1" ] && cp -f "$1" "$2" && cmp -s "$1" "$2" ||
        abort "! 无法迁移 $1，原模块未修改"
}
copy_tree() {
    [ -d "$1" ] || return 0
    [ ! -L "$1" ] && [ -z "$(find "$1" ! -type d ! -type f -print -quit)" ] &&
        mkdir -p "$2" && cp -a "$1/." "$2/" || abort "! 无法迁移 $1，请检查目录和链接"
}

for f in "$old"/*.conf "$old"/.cvchg_disabled "$old"/.uvctl_disabled; do
    [ ! -e "$f" ] || copy_file "$f" "$MODPATH/${f##*/}"
done
copy_tree "$old/data" "$MODPATH/data"
rm -rf "$MODPATH/data/.walt_lock" "$MODPATH/data/.walt_lock.reclaim"
rm -f "$MODPATH/data/.active_session" "$MODPATH/data/.tz_cache" "$MODPATH/data/.curr_unit" \
    "$MODPATH/data/.thermal_active" "$MODPATH/data/.thermal_tripped" "$MODPATH/data/.svooc_active" "$MODPATH/data/.walt.lock"
mkdir -p "$MODPATH/data/logs"
[ -f "$MODPATH/bushi_thermal.conf" ] || echo THERMAL_ENABLE=0 > "$MODPATH/bushi_thermal.conf"
[ -f "$MODPATH/bushi_tuning.conf" ] || printf 'WALT_OPT=1\nDEEP_SLEEP_SYNC=1\nART_ISA_OPT=1\nPTSHARE_AUTO=1\n' > "$MODPATH/bushi_tuning.conf"

set_perm_recursive "$MODPATH" 0 0 0755 0644
for f in "$MODPATH"/*.sh "$MODPATH"/bin/*.sh; do
    set_perm "$f" 0 0 0755
done
for f in "$MODPATH"/bin/*_guard.sh "$MODPATH/system/vendor/bin/modprobe"; do
    set_perm "$f" 0 0 0755 u:object_r:vendor_file:s0
done

for part in cvchg uvctl; do
    dst="$MODPATH/$part"
    set_perm "$dst/bin/$part" 0 0 0755
    set_perm "$dst/bin/$part.ko" 0 0 0644
    # Keep the state, policy backup and logs from the same source as its config.
    migrated=0
    for src in "$old/$part" "$live/bushi_power/$part" "$live/$part"; do
        [ ! -L "$src" ] || abort "! 旧模块路径异常 $src"
        [ -f "$src/$part.conf" ] || continue
        copy_file "$src/$part.conf" "$dst/$part.conf"
        if [ "$part" = uvctl ]; then
            for f in state.conf devicepolicy.orig.xml; do
                [ ! -e "$src/$f" ] || copy_file "$src/$f" "$dst/$f"
            done
            if grep -Eiq '^[[:space:]]*MODE[[:space:]]*=[[:space:]]*(b|deep|deep_calib|calib)([[:space:]#]|$)' "$dst/uvctl.conf" ||
               grep -Eiq '^(HW_DIRTY=(1|true|on|yes)|ACTIVE_MODE=b)([[:space:]#]|$)' "$dst/state.conf" 2>/dev/null; then
                abort "! 请先在旧模块恢复原厂并切回 A1 后重试"
            fi
            if grep -q '^POLICY_ORIG=existed' "$dst/state.conf" 2>/dev/null; then
                [ -s "$dst/devicepolicy.orig.xml" ] || abort "! 原厂策略备份缺失"
            fi
        fi
        copy_tree "$src/logs" "$dst/logs"
        # Discard runtime locks, PID files and cached thermal state.
        rm -rf "$dst/logs"/.[!.]* "$dst/logs"/..?*
        ui_print "- 已迁移 $src 的配置和历史记录"
        migrated=1
        break
    done
    if [ "$part" = cvchg ]; then
        if [ "$migrated" = 0 ]; then
            MODDIR="$dst" "$dst/bin/cvchg" init-conf || abort "! 无法初始化快充配置"
        elif grep -q '^CAP_MAX=' "$dst/cvchg.conf" && ! grep -q '^UFCS_CAP_MAX=' "$dst/cvchg.conf"; then
            sed -i 's/^CAP_MAX=/UFCS_CAP_MAX=/' "$dst/cvchg.conf" || abort "! 快充配置迁移失败"
        fi
        MODDIR="$dst" "$dst/bin/cvchg" check-conf || abort "! 请检查快充配置"
    elif [ "$migrated" = 0 ]; then
        ui_print "- 首次安装解容，默认启用 A1 2800 mV，保留系统电量显示"
    fi
    for f in "$dst"/*.conf "$dst/devicepolicy.orig.xml"; do
        [ ! -f "$f" ] || set_perm "$f" 0 0 0600
    done
done
ui_print "- 默认开启日常调优、PTShare、UFS 自动休眠和 45 秒投票释放，温控放宽默认关闭"
ui_print "- 请核对迁移后停用冲突模块（如 k618_kernel_tuning / bushi_power）并重启。"
