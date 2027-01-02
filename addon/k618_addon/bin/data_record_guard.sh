#!/system/bin/sh
# 6.18 Kernel Add-on: no-op guard for /odm/bin/insmod_oplus_data_record.sh on 6.18
# (avoids failed insmod of stock 6.6.x /vendor/lib/modules/oplus_data_record.ko).
case "$(uname -r 2>/dev/null)" in
	6.18.*|7.3.*)
		exit 0
		;;
esac
if lsmod | grep -q "^oplus_data_record "; then
	exit 0
fi
insmod /vendor/lib/modules/oplus_data_record.ko 2>/dev/null || true
