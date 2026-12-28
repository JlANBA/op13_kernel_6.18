#!/system/bin/sh
MODDIR="${0%/*}"

# Stop SVOOC/PLC daemon and reset overrides
if [ -f "$MODDIR/.svooc_daemon.pid" ]; then
	PID="$(cat "$MODDIR/.svooc_daemon.pid" 2>/dev/null)"
	[ -n "$PID" ] && kill "$PID" 2>/dev/null || true
	rm -f "$MODDIR/.svooc_daemon.pid"
fi
[ -x "$MODDIR/bin/k618_ctl.sh" ] && "$MODDIR/bin/k618_ctl.sh" svooc_reset >/dev/null 2>&1 || true
[ -f /data/adb/k618_swapfile ] && { swapoff /data/adb/k618_swapfile 2>/dev/null || true; rm -f /data/adb/k618_swapfile 2>/dev/null || true; }
[ -x "$MODDIR/bin/k618_ctl.sh" ] && "$MODDIR/bin/k618_ctl.sh" wakeup_set enabled=0 >/dev/null 2>&1 || true
[ -x "$MODDIR/bin/k618_ctl.sh" ] && "$MODDIR/bin/k618_ctl.sh" gpu_uv_reset >/dev/null 2>&1 || true

# Cleanly uninstall cvchg & uvctl (stops daemons, restores hooks/votables, rmmods .ko)
if [ -x "$MODDIR/cvchg/bin/cvchg" ]; then
	MODDIR="$MODDIR/cvchg" "$MODDIR/cvchg/bin/cvchg" uninstall >/dev/null 2>&1 || true
fi
if [ -x "$MODDIR/uvctl/bin/uvctl" ]; then
	MODDIR="$MODDIR/uvctl" "$MODDIR/uvctl/bin/uvctl" uninstall >/dev/null 2>&1 || true
fi
