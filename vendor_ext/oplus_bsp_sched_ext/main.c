// SPDX-License-Identifier: GPL-2.0-only
/*
 * Copyright (C) 2024 Oplus. All rights reserved.
 */
#include <linux/sched.h>
#include <linux/init.h>
#include <linux/types.h>
#include <linux/kernel.h>
#include <linux/module.h>
#include <linux/kprobes.h>
#include <linux/vmalloc.h>
#include "hmbird_CameraScene/hmbird_CameraScene.h"
#include "hmbird_II/hmbird_II.h"
#include "hmbird_kfunc.h"
#include "hmbird_parse_dts.h"
#include "hmbird_dfx.h"
#include "hmbird_minidump.h"

/* O(1) lockless scx_entity pool for OP13 oplus_task_struct compatibility */
#define SCX_ENTITY_SLOTS 32768
static struct scx_entity *scx_entity_pool;

struct scx_entity *get_oplus_ext_entity(struct task_struct *p)
{
	if (unlikely(!p || !scx_entity_pool))
		return NULL;
	return &scx_entity_pool[(unsigned int)p->pid & (SCX_ENTITY_SLOTS - 1)];
}

void locking_state_systrace_c(unsigned int cpu, struct task_struct *p)
{
}

void ux_state_systrace_c(unsigned int cpu, struct task_struct *p)
{
}

void hmbird_update_ux_state_cb_init(int (*func)(struct task_struct *p, int ux_state))
{
}

extern int hmbird_common_sysctl_init(void);
extern void hmbird_common_sysctl_deinit(void);

int hmbird_common_lookup_symbols(void) { return 0; }
int hmbird_prepare_and_check(void);
static int __init hmbird_common_init(void)
{
	scx_entity_pool = vzalloc(sizeof(*scx_entity_pool) * SCX_ENTITY_SLOTS);
	if (!scx_entity_pool)
		return -ENOMEM;
	if (hmbird_prepare_and_check() < 0) {
		pr_err("hmbird: sched_ext[init] hmbird_prepare_and_check failed\n");
		return 0;
	}
	if (!(HMBIRD_EXT == get_hmbird_config_type())) {
		pr_err("hmbird: sched_ext[init] no config dts.\n");
		return 0;
	}
	hmbird_common_lookup_symbols();
	pre_hmbird_kfunc_register();
	hmbird_kfunc_register();
	hmbird_common_sysctl_init();
	hmbird_II_init();
	hmbird_CameraScene_init();
	hmbird_dfx_init();
	hmbird_minidump_init();
	return 0;
}

static void __exit hmbird_common_exit(void)
{
	if (!(HMBIRD_EXT == get_hmbird_config_type())) {
		pr_info("hmbird: sched_ext[exit] no config dts.\n");
		vfree(scx_entity_pool);
		scx_entity_pool = NULL;
		return;
	}
	hmbird_common_sysctl_deinit();
	hmbird_II_exit();
	hmbird_CameraScene_exit();
	hmbird_dfx_exit();
	hmbird_minidump_exit();
	vfree(scx_entity_pool);
	scx_entity_pool = NULL;
}

module_init(hmbird_common_init);
module_exit(hmbird_common_exit);
MODULE_LICENSE("GPL v2");
