// SPDX-License-Identifier: GPL-2.0
/* ARM64 smoke test, built solely against this kernel's exported ABI. */
#include "nolibc.h"
#include <linux/android/binder.h>
#include <sys/reboot.h>

int main(void)
{
	const char *devices[] = {
		"/dev/binderfs/binder", "/dev/binderfs/hwbinder",
		"/dev/binderfs/vndbinder"
	};
	/* When /init execs us as PID 1, shut down this test guest. */
	if (getpid() == 1)
		return reboot(LINUX_REBOOT_CMD_POWER_OFF);
	for (unsigned i = 0; i < sizeof(devices)/sizeof(devices[0]); ++i) {
		struct binder_version ver = {0};
		int fd = open(devices[i], O_RDWR);
		if (fd < 0) {
			perror(devices[i]);
			return 1;
		}
		if (ioctl(fd, BINDER_VERSION, &ver)) {
			perror("BINDER_VERSION");
			return 2;
		}
		close(fd);
		printf("%s protocol %d\n", devices[i], ver.protocol_version);
		if (ver.protocol_version != BINDER_CURRENT_PROTOCOL_VERSION)
			return 3;
	}
	return 0;
}
