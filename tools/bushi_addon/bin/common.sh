#!/system/bin/sh
# Shared by boot callbacks, uninstall and the WebUI. MODDIR is the addon root.
EXPECTED_RELEASE='@RELEASE@'
TUNING_CONF="$MODDIR/bushi_tuning.conf"
LOG_DIR="$MODDIR/data/logs"
LOG_FILE="$LOG_DIR/bushi_addon.log"
SVOOC_PIDFILE="$MODDIR/.svooc_daemon.pid"

klog() {
    mkdir -p "$LOG_DIR"
    printf '[%s] %s\n' "$(date '+%m-%d %H:%M:%S')" "$*" >> "$LOG_FILE"
    if [ "$(wc -c < "$LOG_FILE")" -gt 163840 ]; then
        tail -n 400 "$LOG_FILE" > "$LOG_FILE.$$" && mv -f "$LOG_FILE.$$" "$LOG_FILE"
    fi
}

supported() {
    [ "$(getprop ro.product.model)" = PJZ110 ] || return 1
    case "$(uname -r)" in 7.3.*) return 0 ;; *) return 1 ;; esac
}

enabled() {
    [ -d "$1" ] && [ ! -e "$1/disable" ] && [ ! -e "$1/remove" ]
}

release_matches() {
    [ "$(cat /proc/sys/kernel/osrelease)" = "$EXPECTED_RELEASE" ]
}

# Boot flags default on, including when upgrading an older configuration.
boot_flag() {
    ! grep -qx "$1=0" "$TUNING_CONF" 2>/dev/null
}

conflict() {
    local id
    case "$1" in
        cvchg) set -- cvchg op13-cvchg op13_cvchg ;;
        uvctl) set -- uvctl uv2800 op13-battery-unlock op13_battery_unlock ;;
        *) return 1 ;;
    esac
    for id in k618_kernel_tuning bushi_power "$@"; do
        if enabled "/data/adb/modules/$id"; then
            echo "$id"
            return 0
        fi
    done
    return 1
}

# Use the same environment as the pinned standalone launchers.
companion() (
    part=$1
    shift
    MODDIR="$MODDIR/$part"
    export MODDIR
    unset CONF LOG_DIR
    cd "$MODDIR" || exit 1
    if [ "$part" = cvchg ]; then
        export CONF="$MODDIR/cvchg.conf" LOG_DIR="$MODDIR/logs"
    fi
    exec "$MODDIR/bin/$part" "$@"
)

boot_companion() {
    local part="$1" event="$2" other
    if ! release_matches; then
        klog "$event: $part 暂停，需要 $EXPECTED_RELEASE"
    elif other="$(conflict "$part")"; then
        klog "$event: $part 暂停，检测到 $other"
    elif [ -e "$MODDIR/.${part}_disabled" ]; then
        klog "$event: $part 已停用"
    elif ! companion "$part" "$event" >/dev/null 2>&1; then
        klog "$event: $part 启动失败"
    fi
}

# Run inside a background subshell so exec replaces it without leaving a parent sh alive.
boot_companion_exec() {
    local part="$1" event="$2" other log_dir="$LOG_DIR"
    if ! release_matches; then
        klog "$event: $part 暂停，需要 $EXPECTED_RELEASE"
        return 0
    elif other="$(conflict "$part")"; then
        klog "$event: $part 暂停，检测到 $other"
        return 0
    elif [ -e "$MODDIR/.${part}_disabled" ]; then
        klog "$event: $part 已停用"
        return 0
    fi
    if [ ! -x "$MODDIR/$part/bin/$part" ] || ! cd "$MODDIR/$part"; then
        klog "$event: $part 启动失败"
        return 1
    fi
    MODDIR="$MODDIR/$part"
    export MODDIR
    unset CONF LOG_DIR
    if [ "$part" = cvchg ]; then
        export CONF="$MODDIR/cvchg.conf" LOG_DIR="$MODDIR/logs"
    fi
    exec "$MODDIR/bin/$part" "$event" >/dev/null 2>&1
    LOG_DIR="$log_dir"
    klog "$event: $part 启动失败"
    return 1
}

daemon_running() {
    local pid
    pid="$(cat "$SVOOC_PIDFILE" 2>/dev/null)" || return 1
    case "$pid" in ''|*[!0-9]*|0|1) return 1 ;; esac
    tr '\000' ' ' < "/proc/$pid/cmdline" 2>/dev/null |
        grep -Fq "$MODDIR/bin/bushi_ctl.sh svooc_daemon " || return 1
    echo "$pid"
}
