// SPDX-License-Identifier: GPL-2.0-only
/*
 * Copyright (C) 2008-2019 OPLUS Mobile Comm Corp., Ltd.
 * OP13 HANS freeze manager. Original authors Kun Zhou and Qingxin Guo.
 * ColorOS 17 ofreezer protocol adapted for 7.3.11 and Rust Binder.
 */
#include <linux/kernel.h>
#include <linux/module.h>
#include <linux/netlink.h>
#include <net/genetlink.h>
#include <trace/hooks/signal.h>
#include "hans.h"

#define NETLINK_PORT_HANS	0x15356
#define HANS_MSG_MIN_LEN	offsetof(struct hans_message, persistent)

static_assert(HANS_MSG_MIN_LEN == 172);
static_assert(sizeof(struct hans_message) == 176);

static atomic_t hans_daemon_port = ATOMIC_INIT(0);
int g_skip_trans_binder_reply = 1;

static int hans_handler(struct sk_buff *skb, struct genl_info *info);

/*
 * Native ofreezer sometimes declares one byte more than its payload.
 * Enforce the v1 minimum and never read beyond the known fields.
 */
static const struct nla_policy hans_genl_policy[HANS_ATTR_MSG_GENL + 1] = {
	[HANS_ATTR_MSG_GENL] = NLA_POLICY_MIN_LEN(HANS_MSG_MIN_LEN),
};

static const struct genl_ops hans_genl_ops[] = {
	{
		.cmd = HANS_CMD_GENL,
		.flags = GENL_ADMIN_PERM,
		.doit = hans_handler,
	},
};

static struct genl_family hans_genl_family = {
	.name = HANS_FAMILY,
	.version = HANS_FAMILY_VERSION,
	.maxattr = HANS_ATTR_MSG_GENL,
	.policy = hans_genl_policy,
	.ops = hans_genl_ops,
	.n_ops = ARRAY_SIZE(hans_genl_ops),
	.resv_start_op = HANS_CMD_GENL + 1,
	.module = THIS_MODULE,
};

bool hans_ready(void)
{
	return atomic_read(&hans_daemon_port) != 0;
}

int hans_report(enum message_type type, int caller_pid, int caller_uid,
		int target_pid, int target_uid, const char *rpc_name, int code)
{
	struct hans_message msg = {
		.type = type, .port = NETLINK_PORT_HANS,
		.caller_pid = caller_pid, .caller_uid = caller_uid,
		.target_pid = target_pid, .target_uid = target_uid,
		.pkg_cmd = -1, .code = code,
	};
	u32 port = atomic_read(&hans_daemon_port);
	struct sk_buff *skb;
	void *hdr;
	int ret;

	if (!port)
		return -ENOTCONN;
	strscpy(msg.rpc_name, rpc_name, sizeof(msg.rpc_name));
	skb = genlmsg_new(nla_total_size(sizeof(msg)), GFP_ATOMIC);
	if (!skb)
		return -ENOMEM;
	hdr = genlmsg_put(skb, port, 0, &hans_genl_family, 0, HANS_CMD_GENL);
	if (!hdr || nla_put(skb, HANS_ATTR_MSG_GENL, sizeof(msg), &msg)) {
		kfree_skb(skb);
		return -EMSGSIZE;
	}
	genlmsg_end(skb, hdr);
	ret = genlmsg_unicast(&init_net, skb, port);
	if (ret == -ECONNREFUSED)
		atomic_cmpxchg(&hans_daemon_port, port, 0);
	if (ret < 0)
		pr_warn_ratelimited("oplus_hans: report %d failed (%d)\n", type, ret);
	return ret;
}

static int hans_kern_support_cgrpv2(void)
{
	return hans_report(PKG, -1, -1, -1, -1, "PKG", HANS_USE_CGRPV2);
}

static int hans_handler(struct sk_buff *skb, struct genl_info *info)
{
	struct hans_message msg = {};
	const struct nlattr *attr;
	int ret;

	if (!skb || !info || !info->attrs || !info->snd_portid)
		return -EINVAL;
	attr = info->attrs[HANS_ATTR_MSG_GENL];
	if (!attr || nla_len(attr) < HANS_MSG_MIN_LEN)
		return -EINVAL;
	/* The extra byte on old messages is padding, never part of persistent. */
	memcpy(&msg, nla_data(attr), HANS_MSG_MIN_LEN);
	if (nla_len(attr) >= sizeof(msg))
		memcpy(&msg.persistent, nla_data(attr) + HANS_MSG_MIN_LEN,
		       sizeof(msg.persistent));
	if (msg.port < 0 || msg.type < 0 || msg.type >= TYPE_MAX)
		return -EINVAL;
	if (msg.type != LOOP_BACK && !hans_ready())
		return -EACCES;

	switch (msg.type) {
	case LOOP_BACK:
		/* ofreezer may use a separate receiving socket. */
		if (!msg.port)
			return -EINVAL;
		atomic_set(&hans_daemon_port, msg.port);
		ret = hans_report(LOOP_BACK, -1, -1, -1, -1, "loop back", CPUCTL_VERSION);
		if (ret < 0) {
			atomic_cmpxchg(&hans_daemon_port, msg.port, 0);
			return ret;
		}
		return hans_kern_support_cgrpv2();
	case PKG:
		return hans_network_cmd_parse(msg.target_uid, msg.persistent, msg.pkg_cmd);
	case FROZEN_TRANS:
	case CPUCTL_TRANS:
		if (msg.target_uid == CHECK_KERN_SUPPORT_CGRPV2)
			return hans_kern_support_cgrpv2();
		if (msg.target_uid == SKIP_TRANS_BINDER_REPLY ||
		    msg.target_uid == UNSKIP_TRANS_BINDER_REPLY) {
			WRITE_ONCE(g_skip_trans_binder_reply,
				   msg.target_uid == SKIP_TRANS_BINDER_REPLY);
			pr_debug("oplus_hans: g_skip_trans_binder_reply=%d\n",
				 READ_ONCE(g_skip_trans_binder_reply));
			return 0;
		}
		if (msg.target_uid < 0)
			return -EINVAL;
		hans_check_frozen_transcation(msg.target_uid, msg.type, msg.persistent);
		return 0;
	default:
		return -EINVAL;
	}
}

static int __init hans_core_init(void)
{
	int ret;

	hans_binder_init();
	ret = hans_netfilter_init();
	if (ret)
		goto failed;
	ret = op13_hans_register(&hans_binder_ops);
	if (ret)
		goto remove_netfilter;
	ret = register_trace_android_vh_do_send_sig_info(send_signal_handler, NULL);
	if (ret)
		goto remove_binder;
	/* Publish LOOP_BACK only after all producers are ready. */
	ret = genl_register_family(&hans_genl_family);
	if (!ret) {
		pr_info("oplus_hans: ofreezer ready (Rust Binder)\n");
		return 0;
	}
	unregister_trace_android_vh_do_send_sig_info(send_signal_handler, NULL);
	tracepoint_synchronize_unregister();
remove_binder:
	op13_hans_unregister(&hans_binder_ops);
remove_netfilter:
	hans_netfilter_deinit();
failed:
	pr_err("oplus_hans: initialization failed (%d)\n", ret);
	return ret;
}

static void __exit hans_core_exit(void)
{
	unregister_trace_android_vh_do_send_sig_info(send_signal_handler, NULL);
	tracepoint_synchronize_unregister();
	op13_hans_unregister(&hans_binder_ops);
	hans_netfilter_deinit();
	genl_unregister_family(&hans_genl_family);
	atomic_set(&hans_daemon_port, 0);
	hans_network_clear();
}

module_init(hans_core_init);
module_exit(hans_core_exit);
MODULE_LICENSE("GPL v2");
MODULE_AUTHOR("Kun Zhou, Qingxin Guo");
MODULE_DESCRIPTION("OP13 ColorOS 17 HANS freeze notifications for Rust Binder");
