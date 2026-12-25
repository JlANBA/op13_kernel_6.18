#!/bin/sh
# Run only inside the disposable virt guest.
exec </dev/ttyAMA0 >/dev/ttyAMA0 2>&1
export PATH=/bin
finish() {
    echo "GKI7311: $1"
    exec /bin/binder-test
}
bb=/bin/busybox
$bb mount -t proc proc /proc || finish FAIL
$bb mount -t sysfs sysfs /sys || finish FAIL
$bb uname -a
$bb cat /sys/devices/system/cpu/online
$bb mount -t binder binder /dev/binderfs || finish FAIL
/bin/binder-test || finish FAIL
$bb mount -t debugfs debugfs /sys/kernel/debug || finish FAIL
for node in src_node dst_node; do
    path=/sys/kernel/debug/interconnect/test_client/$node
    echo virt-test > "$path" || finish FAIL
    $bb grep -q '^virt-test$' "$path" || finish FAIL
done
echo 'ICC debugfs string read/write OK'
$bb insmod /tcp_bbr.ko || finish FAIL
$bb grep '^tcp_bbr ' /proc/modules || finish FAIL
$bb grep -w bbr /proc/sys/net/ipv4/tcp_available_congestion_control || finish FAIL
$bb rmmod tcp_bbr || finish FAIL
if $bb grep -q '^tcp_bbr ' /proc/modules; then finish FAIL; fi
echo "tcp_bbr inserted and removed"
if [ -f /pjz110_selftest.ko ]; then
    $bb insmod /pjz110_selftest.ko || finish FAIL
    $bb rmmod pjz110_selftest || finish FAIL
fi
if [ -f /soc/list ]; then
    failed=0
    while read -r module; do
        echo "SOC loading $module"
        name=$($bb echo "${module%.ko}" | $bb tr '-' '_')
        if $bb insmod "/soc/$module" && $bb grep -q "^$name " /proc/modules; then
            echo "SOC loaded $module"
        else
            echo "SOC failed $module"
            failed=1
        fi
    done < /soc/list
    if $bb grep -q '^qrtr ' /proc/modules; then
        /bin/qrtr-test || finish FAIL
    fi
    [ "$failed" = 0 ] || finish FAIL
fi
finish PASS
