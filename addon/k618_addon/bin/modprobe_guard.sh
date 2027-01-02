#!/vendor/bin/sh
# 6.18 Kernel Add-on: protect 6.18 rmnet/wlan/sensor modules from stock /vendor/bin/modprobe calls (e.g. nicmd.rc).
# Installed via KSU/metamodule overlay at /vendor/bin/modprobe (replaces symlink without touching /vendor/bin/toolbox).

[ -n "$K618_MP_GUARD" ] && exit 1
export K618_MP_GUARD=1

case "$(uname -r 2>/dev/null)" in
	6.18.*|7.3.*)
		for arg in "$@"; do
			case "$arg" in
				rmnet_shs|rmnet_perf|rmnet_offload|qca_cld3*|oplus_data_record*)
					echo "[k618] blocked stock modprobe ($*) on 6.18" > /dev/kmsg 2>/dev/null || true
					printf '[%s] guard: blocked stock modprobe (%s)\n' "$(date '+%m-%d %H:%M:%S' 2>/dev/null)" "$*" >> /data/adb/modules/k618_kernel_tuning/data/logs/k618.log 2>/dev/null || true
					exit 0
					;;
			esac
		done
		;;
esac

exec /vendor/bin/toolbox modprobe "$@"
