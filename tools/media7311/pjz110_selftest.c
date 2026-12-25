// SPDX-License-Identifier: GPL-2.0-only
/* Disposable guest only. Exercise the exact KGSL waiting helper without a GPU. */
#include <linux/bitmap.h>
#include <linux/module.h>
#include <linux/slab.h>
#include "kgsl_timeline_wait.h"

static const char *test_name(struct dma_fence *fence)
{
	return "pjz110-selftest";
}

static const struct dma_fence_ops test_ops = {
	.get_driver_name = test_name,
	.get_timeline_name = test_name,
};

static int test_wait(bool threshold_one)
{
	struct dma_fence_array *array;
	struct dma_fence **fences;
	struct dma_fence *base;
	int ret = -ENOMEM;
	int i;

	fences = kcalloc(2, sizeof(*fences), GFP_KERNEL);
	if (!fences)
		return ret;
	for (i = 0; i < 2; i++) {
		fences[i] = kzalloc(sizeof(*fences[i]), GFP_KERNEL);
		if (!fences[i])
			goto free_children;
		dma_fence_init(fences[i], &test_ops, NULL, dma_fence_context_alloc(1), 1);
	}
	array = dma_fence_array_create(2, fences, dma_fence_context_alloc(1), 1);
	if (!array)
		goto free_children;
	base = &array->base;
	ret = -EINVAL;
	if (threshold_one) {
		/* The legacy speculative sync fd and SYNX test ABI use this threshold. */
		atomic_set(&array->num_pending, 1);
		dma_fence_enable_signaling(base);
		if (dma_fence_is_signaled(base))
			goto done;
		dma_fence_signal(fences[1]);
		if (dma_fence_wait_timeout(base, false, HZ) <= 0)
			goto done;
	} else {
		if (kgsl_wait_timelines(base, true, 0) != -EBUSY ||
		    kgsl_wait_timelines(base, false, 0) != -EBUSY ||
		    kgsl_wait_timelines(base, true, 1) != -ETIMEDOUT ||
		    kgsl_wait_timelines(base, false, 1) != -ETIMEDOUT)
			goto done;
		dma_fence_signal(fences[1]);
		if (kgsl_wait_timelines(base, true, 0) ||
		    kgsl_wait_timelines(base, true, HZ) ||
		    kgsl_wait_timelines(fences[1], true, 0) ||
		    kgsl_wait_timelines(base, false, 0) != -EBUSY)
			goto done;
		dma_fence_signal(fences[0]);
		if (kgsl_wait_timelines(base, false, HZ))
			goto done;
	}
	ret = 0;
done:
	dma_fence_check_and_signal(fences[0]);
	dma_fence_check_and_signal(fences[1]);
	irq_work_sync(&array->work);
	dma_fence_put(base);
	return ret;

free_children:
	while (i--)
		dma_fence_put(fences[i]);
	kfree(fences);
	return ret;
}

static int __init pjz110_selftest_init(void)
{
	DECLARE_BITMAP(map, 65);
	int ret;

	bitmap_fill(map, 65);
	if (bitmap_find_next_zero_area(map, 65, 0, 1, 0) != 65)
		return -EINVAL;
	__clear_bit(64, map);
	if (bitmap_find_next_zero_area(map, 65, 0, 1, 0) != 64 ||
	    bitmap_find_next_zero_area(map, 65, 0, 2, 0) != 65)
		return -EINVAL;
	/* No two-page span after the cursor. A retry from zero must see the hole. */
	bitmap_clear(map, 4, 2);
	if (bitmap_find_next_zero_area(map, 65, 6, 2, 1) != 65 ||
	    bitmap_find_next_zero_area(map, 65, 0, 2, 1) != 4)
		return -EINVAL;
	ret = test_wait(false);
	if (!ret)
		ret = test_wait(true);
	if (!ret)
		pr_info("PJZ110 bitmap and DMA fence tests passed\n");
	return ret;
}

static void __exit pjz110_selftest_exit(void) {}
module_init(pjz110_selftest_init);
module_exit(pjz110_selftest_exit);
MODULE_DESCRIPTION("PJZ110 7.3 guest-only bitmap and DMA fence tests");
MODULE_LICENSE("GPL");
