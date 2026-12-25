/* SPDX-License-Identifier: GPL-2.0-only */
/*
 * Copyright (C) 2025 Oplus. All rights reserved.
 */
#ifndef _HMBIRD_COMMON_H_
#define _HMBIRD_COMMON_H_

#include <linux/sa_common.h>
#include <linux/cpumask.h>

struct scx_entity {
	/* for Hmbird II scene */
	unsigned long			sched_prop;
	unsigned long			scx_hmbird_user_affinity;
	unsigned long			scx_mask_flag;
	cpumask_t			cpus_mask_back;
	/* for Camera scene */
	int				stage;
	int				pipeline;
};

enum hb_scx_helper_type {
	HB_SCX_HELPER_NONE = -1,
	HB_SCX_HELPER_SCHED_EXT = 0,
	HB_SCX_HELPER_ENABLE,
	HB_SCX_HELPER_MAX,
};

extern struct task_struct *hb_scx_helper_tasks[HB_SCX_HELPER_MAX];

bool hb_is_scx_helper_task(struct task_struct *p);
int hb_scx_helper_slot_update(struct task_struct *p, u32 type);
void hb_scx_helper_slot_clear(u32 type);
extern struct scx_entity *get_oplus_ext_entity(struct task_struct *p);

#endif /* _HMBIRD_COMMON_H_ */
