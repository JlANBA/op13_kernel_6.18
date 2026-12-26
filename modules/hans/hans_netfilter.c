// SPDX-License-Identifier: GPL-2.0-only
/*
 * Copyright (C) 2008-2019 OPLUS Mobile Comm Corp., Ltd.
 * OP13 HANS TCP wakeups and persistent UID tracking.
 */
#include <linux/hashtable.h>
#include <linux/netfilter.h>
#include <linux/netfilter_ipv4.h>
#include <linux/netfilter_ipv6.h>
#include <linux/slab.h>
#include <net/inet_sock.h>
#include <net/ip.h>
#include <net/ipv6.h>
#include <net/net_namespace.h>
#include <net/sock.h>
#include <net/tcp.h>
#include "hans.h"

struct hans_uid {
	uid_t uid;
	bool persistent;
	bool monitored;
	bool received;
	unsigned long last_arrival;
	struct hlist_node node;
};

static DEFINE_HASHTABLE(uid_map, 6);
static DEFINE_SPINLOCK(map_lock);

static struct hans_uid *hans_find_uid(uid_t uid)
{
	struct hans_uid *entry;

	hash_for_each_possible(uid_map, entry, node, uid)
		if (entry->uid == uid)
			return entry;
	return NULL;
}

static void hans_prune_uid(struct hans_uid *entry)
{
	if (!entry->monitored && !entry->persistent) {
		hash_del(&entry->node);
		kfree(entry);
	}
}

void hans_network_clear(void)
{
	struct hans_uid *entry;
	struct hlist_node *tmp;
	int bucket;

	spin_lock_bh(&map_lock);
	hash_for_each_safe(uid_map, bucket, tmp, entry, node) {
		hash_del(&entry->node);
		kfree(entry);
	}
	spin_unlock_bh(&map_lock);
}

int hans_network_cmd_parse(uid_t uid, int persistent, enum pkg_cmd cmd)
{
	struct hans_uid *entry;
	bool wake = false;

	if (cmd == DEL_ALL_UID) {
		hans_network_clear();
		return 0;
	}
	if (cmd != ADD_ONE_UID && cmd != DEL_ONE_UID)
		return -EINVAL;

	spin_lock_bh(&map_lock);
	entry = hans_find_uid(uid);
	if (!entry && cmd == ADD_ONE_UID && persistent != 2) {
		entry = kzalloc(sizeof(*entry), GFP_ATOMIC);
		if (!entry) {
			spin_unlock_bh(&map_lock);
			return -ENOMEM;
		}
		entry->uid = uid;
		hash_add(uid_map, &entry->node, uid);
	}
	if (entry) {
		if (cmd == DEL_ONE_UID) {
			entry->monitored = false;
		} else if (persistent == 1) {
			entry->persistent = true;
		} else if (persistent == 2) {
			entry->persistent = false;
			entry->received = false;
		} else if (!entry->monitored) {
			/* Close the race between the last TCP payload and freezing. */
			wake = entry->persistent && entry->received &&
			       time_before(jiffies, entry->last_arrival + HZ);
			entry->monitored = !wake;
		}
		hans_prune_uid(entry);
	}
	spin_unlock_bh(&map_lock);

	if (wake)
		return hans_report(PKG, -1, uid, -1, uid, "PKG", -1);
	return 0;
}

static unsigned int hans_nf_ipv4v6_in(void *priv, struct sk_buff *skb,
				       const struct nf_hook_state *state)
{
	struct hans_uid *entry;
	struct tcphdr buf, *tcp;
	unsigned short fragment = 0;
	unsigned int offset = 0;
	struct sock *sk;
	uid_t uid;
	bool wake = false;

	if (!hans_ready() || !skb || !state || !state->in)
		return NF_ACCEPT;
	sk = skb_to_full_sk(skb);
	if (!sk || !sk_fullsock(sk))
		return NF_ACCEPT;
	uid = __kuid_val(sk_uid(sk));
	if (uid < MIN_USERAPP_UID)
		return NF_ACCEPT;

	if (state->pf == NFPROTO_IPV4) {
		if (ip_hdr(skb)->protocol != IPPROTO_TCP || ip_is_fragment(ip_hdr(skb)))
			return NF_ACCEPT;
		offset = skb_network_offset(skb) + ip_hdrlen(skb);
	} else if (ipv6_find_hdr(skb, &offset, -1, &fragment, NULL) != IPPROTO_TCP ||
		   fragment) {
		return NF_ACCEPT;
	}
	tcp = skb_header_pointer(skb, offset, sizeof(buf), &buf);
	if (!tcp || tcp->doff < 5 || offset + tcp->doff * 4 > skb->len)
		return NF_ACCEPT;

	spin_lock_bh(&map_lock);
	entry = hans_find_uid(uid);
	if (entry) {
		if (entry->persistent && skb->len > offset + tcp->doff * 4) {
			entry->last_arrival = jiffies;
			entry->received = true;
		}
		wake = entry->monitored;
		entry->monitored = false;
		hans_prune_uid(entry);
	}
	spin_unlock_bh(&map_lock);
	if (wake)
		hans_report(PKG, -1, -1, -1, uid, "PKG", -1);
	return NF_ACCEPT;
}

static const struct nf_hook_ops hans_nf_ops[] = {
	{
		.hook = hans_nf_ipv4v6_in,
		.pf = NFPROTO_IPV4,
		.hooknum = NF_INET_LOCAL_IN,
		.priority = NF_IP_PRI_SELINUX_LAST + 1,
	}, {
		.hook = hans_nf_ipv4v6_in,
		.pf = NFPROTO_IPV6,
		.hooknum = NF_INET_LOCAL_IN,
		.priority = NF_IP6_PRI_SELINUX_LAST + 1,
	},
};

static int hans_net_init(struct net *net)
{
	return nf_register_net_hooks(net, hans_nf_ops, ARRAY_SIZE(hans_nf_ops));
}

static void hans_net_exit(struct net *net)
{
	nf_unregister_net_hooks(net, hans_nf_ops, ARRAY_SIZE(hans_nf_ops));
}

static struct pernet_operations hans_pernet_ops = {
	.init = hans_net_init,
	.exit = hans_net_exit,
};

int hans_netfilter_init(void)
{
	int ret = register_pernet_subsys(&hans_pernet_ops);

	if (ret)
		synchronize_net();
	return ret;
}

void hans_netfilter_deinit(void)
{
	unregister_pernet_subsys(&hans_pernet_ops);
	synchronize_net();
}
