/* SPDX-License-Identifier: GPL-2.0-only */
/*
 * Copyright (C) 2008-2019 OPLUS Mobile Comm Corp., Ltd.
 * OP13 SM8750 d50b305f7da9 + ColorOS 17 ofreezer protocol (1cabf62f817c).
 */
#ifndef _OP13_HANS_H
#define _OP13_HANS_H

#include <linux/op13_hans.h>

#define MIN_USERAPP_UID		10000
#define MAX_SYSTEM_UID		2000
#define HANS_SYSTEM_UID		1000
#define INTERFACETOKEN_BUFF_SIZE 140
#define PARCEL_OFFSET		16
#define CPUCTL_VERSION		2
#define HANS_USE_CGRPV2		(-99)
#define HANS_TRANS_BINDER_REPLY	(-100)
#define HANS_TRANS_BINDER_TRANSACTION (-200)
#define CHECK_KERN_SUPPORT_CGRPV2 (-8000)
#define SKIP_TRANS_BINDER_REPLY	(-9000)
#define UNSKIP_TRANS_BINDER_REPLY (-9001)
#define FROZEN_BINDER_ALL	2
#define INCOMING_TRANSACTION_IGNORE_TIME 1800000

#define HANS_FAMILY_VERSION	1
#define HANS_FAMILY		"oplus_hans"
#define HANS_ATTR_MSG_GENL	1
#define HANS_CMD_GENL		1

/* Native ABI. ofreezer 1.0 stops before persistent. */
struct hans_message {
	int type;
	int port;
	int caller_uid;
	int caller_pid;
	int target_pid;
	int target_uid;
	int pkg_cmd;
	int code;
	char rpc_name[INTERFACETOKEN_BUFF_SIZE];
	int persistent;
};

enum message_type {
	ASYNC_BINDER,
	SYNC_BINDER,
	FROZEN_TRANS,
	SIGNAL,
	PKG,
	SYNC_BINDER_CPUCTL,
	SIGNAL_CPUCTL,
	CPUCTL_TRANS,
	LOOP_BACK,
	TYPE_MAX
};

enum pkg_cmd {
	ADD_ONE_UID,
	DEL_ONE_UID,
	DEL_ALL_UID,
};

extern int g_skip_trans_binder_reply;
extern const struct op13_hans_ops hans_binder_ops;

bool hans_ready(void);
int hans_report(enum message_type type, int caller_pid, int caller_uid,
		int target_pid, int target_uid, const char *rpc_name, int code);
void hans_check_frozen_transcation(uid_t uid, enum message_type type, int check_type);
void hans_binder_init(void);
void send_signal_handler(void *data, int sig, struct task_struct *killer,
			 struct task_struct *dst);
int hans_network_cmd_parse(uid_t uid, int persistent, enum pkg_cmd cmd);
int hans_netfilter_init(void);
void hans_netfilter_deinit(void);
void hans_network_clear(void);

#endif
