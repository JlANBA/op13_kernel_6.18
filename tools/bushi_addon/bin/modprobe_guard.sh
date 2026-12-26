#!/vendor/bin/sh
# 7.3 Kernel Add-on: protect 7.3 rmnet/wlan/sensor modules from stock /vendor/bin/modprobe calls (e.g. nicmd.rc).
# Installed via KSU/metamodule overlay at /vendor/bin/modprobe (replaces symlink without touching /vendor/bin/toolbox).

[ -n "$BUSHI_MP_GUARD" ] && exit 1
export BUSHI_MP_GUARD=1

case "$(getprop ro.product.model):$(uname -r 2>/dev/null)" in
	PJZ110:7.3.*)
		for arg in "$@"; do
			case "$arg" in
				rmnet_shs|rmnet_perf|rmnet_offload|qca_cld3*|oplus_data_record*)
					echo "[bushi_addon] blocked stock modprobe ($*) on 7.3" > /dev/kmsg 2>/dev/null || true
					printf '[%s] guard: blocked stock modprobe (%s)\n' "$(date '+%m-%d %H:%M:%S' 2>/dev/null)" "$*" >> /data/adb/modules/bushi_addon/data/logs/bushi_addon.log 2>/dev/null || true
					exit 0
					;;
			esac
		done
		;;
esac

exec /vendor/bin/toolbox modprobe "$@"
