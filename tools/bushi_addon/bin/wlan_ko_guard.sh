#!/vendor/bin/sh
# 7.3 Kernel Add-on: protect 7.3 qca_cld3_peach_v2 from ColorOS wifiDriverReload.
# Stock /odm/bin/wlan_ko_insmod.sh runs `rmmod qca_cld3_peach_v2` then `insmod /vendor/lib/modules/qca_cld3_peach_v2.ko`,
# which is the stock 6.6.x module and fails vermagic on 7.3, leaving Wi-Fi dead until reboot.

case "$(uname -r 2>/dev/null)" in
	7.3.*)
		if grep -q "^qca_cld3_peach_v2 " /proc/modules 2>/dev/null; then
			echo "[bushi_addon] blocked stock wlan_ko_insmod.sh: keeping 7.3 qca_cld3_peach_v2 loaded" > /dev/kmsg 2>/dev/null || true
			printf '[%s] guard: blocked stock wlan_ko_insmod.sh (kept 7.3 Wi-Fi driver)\n' "$(date '+%m-%d %H:%M:%S' 2>/dev/null)" >> /data/adb/modules/bushi_addon/data/logs/bushi_addon.log 2>/dev/null || true
			exit 0
		fi
		;;
esac

echo "oplus wlan try to insmod wlan ko again" > /dev/kmsg 2>/dev/null || true
rmmod qca_cld3_peach_v2 2>/dev/null || true
sleep 2
insmod /vendor/lib/modules/qca_cld3_peach_v2.ko 2>/dev/null || true
