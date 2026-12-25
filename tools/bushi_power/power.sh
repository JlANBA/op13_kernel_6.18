#!/system/bin/sh
# Sourced by the four KernelSU callbacks and both WebUI shims.
bp_allowed() {
    [ "$(getprop ro.product.model)" = PJZ110 ] &&
        [ "$(cat /proc/sys/kernel/osrelease)" = @RELEASE@ ] ||
        { echo "请启动 PJZ110 的 @LABEL@ 内核" >&2; return 1; }
    for bp_id in cvchg uvctl uv2800; do
        if [ -d "/data/adb/modules/$bp_id" ] && [ ! -f "/data/adb/modules/$bp_id/disable" ]; then
            echo "请先停用或卸载独立模块 $bp_id 并重启" >&2
            return 1
        fi
    done
    [ ! -f "$BP/disable" ] && [ ! -f "$BP/remove" ]
}

bp_web() {
    bp_allowed || exit 1
    [ -f "$BP/.started" ] || { echo "请先重启以启用合并版" >&2; exit 1; }
    MODDIR=$BP/$1
    export MODDIR
    shift
    unset CONF LOG_DIR
}

bp_run() (
    MODDIR="$BP/$1"
    export MODDIR
    unset CONF LOG_DIR
    cd "$MODDIR" || exit 1
    case "$1" in
        cvchg)
            export CONF="$MODDIR/cvchg.conf" LOG_DIR="$MODDIR/logs"
            exec "$MODDIR/bin/cvchg" "$2" ;;
        uvctl) exec "$MODDIR/bin/uvctl.bin" "$2" ;;
    esac
)

bp_event() {
    if [ "$1" = uninstall ]; then
        # Cleanup remains available after kernel rollback. Do not release another module's votes.
        [ -f "$BP/.started" ] || return 0
        bp_rc=0
        for bp_id in cvchg uvctl; do
            if [ ! -d "/data/adb/modules/$bp_id" ] || [ -f "/data/adb/modules/$bp_id/disable" ]; then
                bp_run "$bp_id" uninstall || bp_rc=1
            fi
        done
        return "$bp_rc"
    fi
    bp_allowed || return 0
    case "$1" in
        service)
            : > "$BP/.started" || return 1
            bp_run uvctl service &
            bp_uv=$!
            bp_rc=0
            bp_run cvchg service || bp_rc=1
            wait "$bp_uv" || bp_rc=1
            return "$bp_rc" ;;
        post-fs-data)
            : > "$BP/.started" || return 1
            bp_rc=0
            bp_run cvchg post-fs-data || bp_rc=1
            bp_run uvctl post-fs-data || bp_rc=1
            return "$bp_rc" ;;
        late-load)
            : > "$BP/.started" || return 1
            bp_run uvctl late-load ;;
        *) return 1 ;;
    esac
}
