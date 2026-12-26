// SPDX-License-Identifier: GPL-2.0-only
/*
 * Copyright (C) 2008-2019 OPLUS Mobile Comm Corp., Ltd.
 * OP13 HANS Binder and signal reporting, adapted for Android Rust Binder.
 */
#include <kernel/sched/sched.h>
#include <linux/freezer.h>
#include <linux/hashtable.h>
#include <linux/sched/jobctl.h>
#include <linux/uaccess.h>
#include <uapi/linux/android/binder.h>
#include "hans.h"

/*
 * Rust Binder has no C binder_procs list, proc lock, fg_todo or binder_thread
 * stack. Index live synchronous transactions and replies by the driver's
 * unique debug ID and target UID. Track only metadata, never Rust pointers.
 * A query is a snapshot between transaction creation and final drop.
 * This also covers error unwinds and cancellation. Fail open at capacity.
 */
#define HANS_MAX_PENDING 8192
struct hans_pending {
	struct hlist_node id_node;
	struct hlist_node uid_node;
	size_t id;
	unsigned long started;
	int from_pid, to_pid;
	uid_t from_uid, to_uid;
	bool reply;
};

static DEFINE_HASHTABLE(pending_id, 10);
static DEFINE_HASHTABLE(pending_uid, 8);
static HLIST_HEAD(available);
static DEFINE_SPINLOCK(pending_lock);
static struct hans_pending records[HANS_MAX_PENDING];

void hans_binder_init(void)
{
	size_t i;

	for (i = 0; i < ARRAY_SIZE(records); i++)
		hlist_add_head(&records[i].id_node, &available);
}

static bool is_frozen_tg(struct task_struct *task)
{
	struct task_struct *leader;
	bool frozen;

	rcu_read_lock();
	leader = READ_ONCE(task->group_leader);
	frozen = cgroup_task_frozen(task) || (READ_ONCE(task->jobctl) & JOBCTL_TRAP_FREEZE) ||
		 !leader || (READ_ONCE(leader->__state) & TASK_FROZEN) || freezing(leader);
	rcu_read_unlock();
	return frozen;
}

static bool is_belong_cpugrp(struct task_struct *task)
{
#ifdef CONFIG_CFS_BANDWIDTH
	struct task_group *tg;
	bool limited;

	rcu_read_lock();
	tg = READ_ONCE(task->sched_task_group);
	limited = tg && READ_ONCE(tg->cfs_bandwidth.quota) != U64_MAX;
	rcu_read_unlock();
	return limited;
#else
	return false;
#endif
}

static void hans_track(const struct op13_hans_txn *txn, int from_pid,
		       uid_t from_uid, int to_pid, uid_t to_uid)
{
	struct hans_pending *p;
	unsigned long flags;

	spin_lock_irqsave(&pending_lock, flags);
	p = hlist_entry_safe(available.first, struct hans_pending, id_node);
	if (!p) {
		spin_unlock_irqrestore(&pending_lock, flags);
		pr_warn_ratelimited("oplus_hans: pending transaction limit reached\n");
		return;
	}
	hlist_del(&p->id_node);
	p->id = txn->id;
	p->started = jiffies;
	p->from_pid = from_pid;
	p->from_uid = from_uid;
	p->to_pid = to_pid;
	p->to_uid = to_uid;
	p->reply = txn->reply;
	hash_add(pending_id, &p->id_node, p->id);
	hash_add(pending_uid, &p->uid_node, p->to_uid);
	spin_unlock_irqrestore(&pending_lock, flags);
}

static void hans_release(size_t id)
{
	struct hans_pending *p;
	unsigned long flags;

	spin_lock_irqsave(&pending_lock, flags);
	hash_for_each_possible(pending_id, p, id_node, id) {
		if (p->id != id)
			continue;
		hash_del(&p->uid_node);
		hash_del(&p->id_node);
		hlist_add_head(&p->id_node, &available);
		break;
	}
	spin_unlock_irqrestore(&pending_lock, flags);
}

void hans_check_frozen_transcation(uid_t uid, enum message_type type, int check_type)
{
	bool detail = check_type == FROZEN_BINDER_ALL;
	bool skip_reply = READ_ONCE(g_skip_trans_binder_reply);
	unsigned long flags;
	struct hans_pending *p;
	int from_pid = -1, from_uid = -1, to_pid = -1;
	int code = 0;

	spin_lock_irqsave(&pending_lock, flags);
	hash_for_each_possible(pending_uid, p, uid_node, uid) {
		if (p->to_uid != uid || (p->reply && skip_reply) ||
		    time_after(jiffies, p->started +
			       msecs_to_jiffies(INCOMING_TRANSACTION_IGNORE_TIME)))
			continue;
		if (detail) {
			if (p->from_uid == uid)
				continue;
			from_pid = p->from_pid;
			from_uid = p->from_uid;
			to_pid = p->to_pid;
		}
		code = p->reply ? HANS_TRANS_BINDER_REPLY : HANS_TRANS_BINDER_TRANSACTION;
		break;
	}
	spin_unlock_irqrestore(&pending_lock, flags);

	if (code)
		hans_report(type, from_pid, from_uid, to_pid, uid,
			    detail ? "FROZEN_TRANS_PROC1" : "FROZEN_TRANS_PROC", code);
}

static void hans_transaction(const struct op13_hans_txn *txn)
{
	uid_t from_uid, to_uid;
	int from_pid, to_pid;
	bool oneway;

	if (!hans_ready() || !txn || !txn->to || !txn->from)
		return;

	from_pid = task_tgid_nr(txn->from);
	from_uid = __kuid_val(task_uid(txn->from));
	to_pid = task_tgid_nr(txn->to);
	to_uid = __kuid_val(task_uid(txn->to));
	oneway = txn->flags & TF_ONE_WAY;
	if (!oneway)
		hans_track(txn, from_pid, from_uid, to_pid, to_uid);

	if (txn->reply) {
		if (to_uid <= MAX_SYSTEM_UID && from_pid != to_pid && is_frozen_tg(txn->to))
			hans_report(SYNC_BINDER, from_pid, from_uid, to_pid, to_uid,
				    "SYNC_BINDER_REPLY", -1);
		return;
	}

	if (!oneway && (to_uid > MIN_USERAPP_UID || to_uid == HANS_SYSTEM_UID) &&
	    is_belong_cpugrp(txn->to))
		hans_report(SYNC_BINDER_CPUCTL, from_pid, from_uid, to_pid, to_uid,
			    "SYNC_BINDER_CPUCTL", -1);

	if (!is_frozen_tg(txn->to))
		return;
	if (to_uid <= MIN_USERAPP_UID || from_pid == to_pid)
		return;

	if (!oneway) {
		hans_report(SYNC_BINDER, from_pid, from_uid, to_pid, to_uid,
			    "SYNC_BINDER", -1);
	} else {
		char parcel[INTERFACETOKEN_BUFF_SIZE];
		char name[INTERFACETOKEN_BUFF_SIZE] = {};
		size_t len = min(txn->len, sizeof(parcel));
		size_t i, n = 0;

		/* Interface token is UTF-16LE following the Parcel header. */
		if (!copy_from_user_nofault(parcel, txn->data, len)) {
			for (i = PARCEL_OFFSET; i + 1 < len && parcel[i]; i += 2)
				name[n++] = parcel[i];
		}
		hans_report(ASYNC_BINDER, from_pid, from_uid, to_pid, to_uid,
			    name, txn->code);
	}
}

static void hans_low_space(struct task_struct *to)
{
	if (hans_ready() && to && is_frozen_tg(to))
		hans_report(ASYNC_BINDER, task_tgid_nr(current), __kuid_val(task_uid(current)),
			    task_tgid_nr(to), __kuid_val(task_uid(to)), "free_buffer_full", -1);
}

const struct op13_hans_ops hans_binder_ops = {
	.transaction = hans_transaction,
	.low_space = hans_low_space,
	.release = hans_release,
};

void send_signal_handler(void *data, int sig, struct task_struct *killer,
			 struct task_struct *dst)
{
	bool fatal = sig == SIGKILL || sig == SIGTERM || sig == SIGABRT || sig == SIGQUIT;

	if (!hans_ready() || !dst || !killer || (!fatal && sig != SIGIO))
		return;
	/* The native daemon uses SIGNAL for both frozen and CPUCTL targets. */
	if ((fatal && is_frozen_tg(dst)) || is_belong_cpugrp(dst))
		hans_report(SIGNAL, task_tgid_nr(killer), __kuid_val(task_uid(killer)),
			    task_tgid_nr(dst), __kuid_val(task_uid(dst)), "signal", sig);
}
