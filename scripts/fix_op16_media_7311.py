#!/usr/bin/env python3
"""Adapt OnePlus 16 (SM8975 / mods8975) native Linux 6.18 techpacks to Linux 7.3.11."""
import os
import re
import sys


def patch_file(path, fn):
    if not os.path.isfile(path):
        return False
    orig = open(path, encoding="utf-8", errors="surrogateescape").read()
    new = fn(orig)
    if new != orig:
        open(path, "w", encoding="utf-8", errors="surrogateescape", newline="").write(new)
        return True
    return False


def fix_dma_fence_common(txt):
    # 1. dma_fence_enable_sw_signaling -> dma_fence_enable_signaling
    txt = txt.replace("dma_fence_enable_sw_signaling(", "dma_fence_enable_signaling(")
    # 2. spin_lock_irqsave(X->lock, flags) -> dma_fence_lock_irqsave(X, flags)
    # Only match pointer derefs (never &obj->lock which is a struct's own spinlock_t)
    txt = re.sub(
        r'spin_lock_irqsave\(\s*([^&,\n][^,\n]*?)->lock\s*,\s*([^)\n]+?)\s*\)',
        r'dma_fence_lock_irqsave(\1, \2)',
        txt,
    )
    txt = re.sub(
        r'spin_unlock_irqrestore\(\s*([^&,\n][^,\n]*?)->lock\s*,\s*([^)\n]+?)\s*\)',
        r'dma_fence_unlock_irqrestore(\1, \2)',
        txt,
    )
    # 3. spin_lock(X->lock) / spin_unlock(X->lock) / kfree(X->lock)
    txt = re.sub(
        r'spin_lock\(\s*([^&)\n][^)\n]*?)->lock\s*\)',
        r'spin_lock(dma_fence_spinlock(\1))',
        txt,
    )
    txt = re.sub(
        r'spin_unlock\(\s*([^&)\n][^)\n]*?)->lock\s*\)',
        r'spin_unlock(dma_fence_spinlock(\1))',
        txt,
    )
    txt = re.sub(
        r'kfree\(\s*([^)\n]*fence[^)\n]*?)->lock\s*\)',
        r'kfree(dma_fence_spinlock(\1))',
        txt,
    )
    # 4. dma_fence_array_create(a, b, c, d, e) -> dma_fence_array_create(a, b, c, d)
    # Handle both single-line and multi-line calls with 5 arguments
    out = []
    pos = 0
    needle = "dma_fence_array_create("
    while True:
        idx = txt.find(needle, pos)
        if idx == -1:
            out.append(txt[pos:])
            break
        out.append(txt[pos:idx])
        start = idx + len(needle)
        depth = 1
        i = start
        commas = []
        while i < len(txt) and depth > 0:
            ch = txt[i]
            if ch == '(':
                depth += 1
            elif ch == ')':
                depth -= 1
                if depth == 0:
                    break
            elif ch == ',' and depth == 1:
                commas.append(i)
            i += 1
        if depth == 0 and len(commas) == 4:
            # Drop the 5th argument (signal_on_any)
            out.append(needle + txt[start:commas[3]] + ")")
            pos = i + 1
        else:
            out.append(needle)
            pos = start
    return "".join(out)


def main():
    vroot = sys.argv[1]
    changed = 0
    dma_targets = [
        "synx-core/msm/synx/synx_util.c",
        "synx-core/msm/synx/synx.c",
        "synx-kernel/msm/synx/synx_test_ioctl.c",
        "mm-drivers/sync_fence/src/qcom_sync_file.c",
        "mm-drivers/hw_fence/include/hw_fence_drv_fence.h",
        "mm-drivers/hw_fence/src/hw_fence_ioctl.c",
        "mm-drivers/hw_fence/src/hw_fence_drv_interop.c",
        "mm-drivers/hw_fence/src/hw_fence_drv_priv.c",
        "mm-drivers/hw_fence/src/hw_fence_drv_debug.c",
        "graphics-kernel/kgsl_timeline.c",
        "graphics-kernel/kgsl_sync.c",
    ]
    for rel in dma_targets:
        if patch_file(os.path.join(vroot, rel), fix_dma_fence_common):
            changed += 1

    # graphics-kernel specific 7.3 API fixes
    if patch_file(
        os.path.join(vroot, "graphics-kernel/kgsl.c"),
        lambda t: t.replace("device->dev->dma_coherent = true;", "dev_set_dma_coherent(device->dev);"),
    ):
        changed += 1

    if patch_file(
        os.path.join(vroot, "graphics-kernel/kgsl_pwrctrl.c"),
        lambda t: t.replace(
            "thermal_of_cooling_device_register(np, name, device,",
            "thermal_of_cooling_device_register(np, 0, name, device,",
        ),
    ):
        changed += 1

    if patch_file(
        os.path.join(vroot, "graphics-kernel/adreno_qmi.c"),
        lambda t: t.replace(
            "kernel_connect(adreno_dev->qmi.sock, (struct sockaddr *)sq,",
            "kernel_connect(adreno_dev->qmi.sock, (struct sockaddr_unsized *)sq,",
        ),
    ):
        changed += 1

    def fix_kgsl_sync_valstr(t):
        old = (
            '\tif (fence->ops == &kgsl_sync_fence_ops) {\n'
            '\t\tlen += scnprintf(buf + len, size - len, ": ");\n'
            '\t\tkgsl_sync_fence_value_str(fence, buf + len, size - len);\n'
            '\t}\n\n'
            '\tif (fence->ops == &kgsl_syncsource_fence_ops) {\n'
            '\t\tlen += scnprintf(buf + len, size - len, ": ");\n'
            '\t\tkgsl_syncsource_fence_value_str(fence, buf + len, size - len);\n'
            '\t}'
        )
        new = "#if (KERNEL_VERSION(6, 16, 0) > LINUX_VERSION_CODE)\n" + old + "\n#endif"
        if old in t and new not in t:
            return t.replace(old, new, 1)
        return t

    if patch_file(os.path.join(vroot, "graphics-kernel/kgsl_sync.c"), fix_kgsl_sync_valstr):
        changed += 1

    print(f"fix_op16_media_7311: {changed} files updated under {vroot}")


if __name__ == "__main__":
    main()
