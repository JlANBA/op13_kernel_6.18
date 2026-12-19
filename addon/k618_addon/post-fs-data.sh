#!/system/bin/sh
MODDIR="${0%/*}"

if [ -x "$MODDIR/cvchg/bin/cvchg" ]; then
	MODDIR="$MODDIR/cvchg" "$MODDIR/cvchg/bin/cvchg" post-fs-data >/dev/null 2>&1 || true
fi
if [ -x "$MODDIR/uvctl/bin/uvctl" ]; then
	MODDIR="$MODDIR/uvctl" "$MODDIR/uvctl/bin/uvctl" post-fs-data >/dev/null 2>&1 || true
fi
