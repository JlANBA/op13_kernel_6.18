// SPDX-License-Identifier: GPL-2.0
/* ARM64 QEMU local transport check. No modem or remote services involved. */
#include "nolibc.h"
#include <linux/qrtr.h>

enum { qrtr_family = 42, datagram = 2, dont_wait = 0x40 };

static int endpoint(struct sockaddr_qrtr *addr)
{
	int fd = syscall(__NR_socket, qrtr_family, datagram, 0);
	unsigned int len = sizeof(*addr);

	if (fd < 0 || syscall(__NR_getsockname, fd, addr, &len) ||
	    len != sizeof(*addr) || addr->sq_family != qrtr_family ||
	    syscall(__NR_bind, fd, addr, len) ||
	    syscall(__NR_getsockname, fd, addr, &len) || !addr->sq_port)
		return -1;
	return fd;
}

int main(void)
{
	const char msg[] = "SM8750 local QRTR";
	char buf[sizeof(msg)];
	struct sockaddr_qrtr a = {}, b = {}, peer = {};
	unsigned int len = sizeof(peer);
	int tx = endpoint(&a), rx = endpoint(&b);

	if (tx < 0 || rx < 0 || a.sq_port == b.sq_port)
		return 1;
	if (syscall(__NR_connect, tx, &b, sizeof(b)) ||
	    syscall(__NR_sendto, tx, msg, sizeof(msg), 0, NULL, 0) != sizeof(msg))
		return 2;
	if (syscall(__NR_recvfrom, rx, buf, sizeof(buf), dont_wait, &peer, &len) != sizeof(msg) ||
	    len != sizeof(peer) || peer.sq_family != qrtr_family ||
	    peer.sq_node != a.sq_node || peer.sq_port != a.sq_port ||
	    memcmp(buf, msg, sizeof(msg)))
		return 3;
	printf("QRTR datagram OK node %u ports %u -> %u\n", a.sq_node, a.sq_port, b.sq_port);
	close(tx);
	close(rx);
	return 0;
}
