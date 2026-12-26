#!/system/bin/sh
MODDIR="${0%/*}"
. "$MODDIR/bin/common.sh" || exit 1

# A PID file may survive a reboot. Check its command line before signalling.
if pid="$(daemon_running)"; then
    kill "$pid" 2>/dev/null || true
fi
rm -f "$SVOOC_PIDFILE"
sh "$MODDIR/bin/bushi_ctl.sh" svooc_reset >/dev/null
sh "$MODDIR/bin/bushi_ctl.sh" thermal_reset >/dev/null

# Allow restoration even after an OTA or kernel rollback.
rc=0
for part in cvchg uvctl; do
    companion "$part" uninstall || rc=1
done
exit "$rc"
