#!/usr/bin/env python3
"""Restore SM8750 (OP13) ipclite global spinlock compatibility in OnePlus 16 (SM8975 / mods8975) synx-core.

SM8975 removed the IPCLITE_CMPXCHG_LOCK DT feature check and hardcoded cmpxchg(0, IPCMEM_APPS+1)
locking, while SM8750 camera ICP/EVA firmware (CICP.FW.8.0 / evass.mbn) uses bitmask fetch_or
locking when IPCLITE_CMPXCHG_LOCK (0x0008) is not set in feature_mask. Restoring the feature check
fixes camera preview freeze / first-open crash and synx_recover SSR on SM8750 while keeping native
OnePlus 16 synx-core/synx-kernel/mm-drivers.
"""
import os
import sys


def patch(path, old, new, label):
    t = open(path, encoding="utf-8", errors="surrogateescape").read()
    if new in t:
        return 0
    if old not in t:
        raise RuntimeError(f"tp_synx8975_fix: anchor not found for {label} in {path}")
    open(path, "w", encoding="utf-8", errors="surrogateescape", newline="").write(t.replace(old, new, 1))
    return 1


def main():
    synx_core = sys.argv[1]
    hdr = os.path.join(synx_core, "msm/synx/ipclite_client.h")
    src = os.path.join(synx_core, "msm/synx/ipclite.c")
    synx_c = os.path.join(synx_core, "msm/synx/synx.c")
    n = 0

    n += patch(
        hdr,
        "\tIPCLITE_GLOBAL_LOCK = 0x0004ULL,\n};",
        "\tIPCLITE_GLOBAL_LOCK = 0x0004ULL,\n\tIPCLITE_CMPXCHG_LOCK = 0x0008ULL,\n};",
        "IPCLITE_CMPXCHG_LOCK enum",
    )

    n += patch(
        src,
        "\t\towner = atomic_cmpxchg((ipclite_atomic_uint32_t *)\n"
        "\t\t\t\t&ipclite->gl_lock_table->global_lock[idx], 0, (IPCMEM_APPS+1));\n\n"
        "\t\tif (!owner)\n"
        "\t\t\tbreak;",
        "\t\tif (get_ipclite_feature(IPCLITE_CMPXCHG_LOCK)) {\n"
        "\t\t\towner = atomic_cmpxchg((ipclite_atomic_uint32_t *)\n"
        "\t\t\t\t\t&ipclite->gl_lock_table->global_lock[idx], 0, (IPCMEM_APPS+1));\n"
        "\t\t\tif (!owner)\n"
        "\t\t\t\tbreak;\n"
        "\t\t} else {\n"
        "\t\t\towner = atomic_fetch_or(1<<IPCMEM_APPS,\n"
        "\t\t\t\t(ipclite_atomic_uint32_t *)&ipclite->gl_lock_table->global_lock[idx]);\n"
        "\t\t\tif (!owner)\n"
        "\t\t\t\tbreak;\n"
        "\t\t\tif (!((1<<IPCMEM_APPS) & owner))\n"
        "\t\t\t\tatomic_fetch_and(~(1<<IPCMEM_APPS),\n"
        "\t\t\t\t\t(ipclite_atomic_uint32_t *)&ipclite->gl_lock_table->global_lock[idx]);\n"
        "\t\t}",
        "ipclite_global_spin_lock_timeout",
    )

    n += patch(
        src,
        "\towner = atomic_cmpxchg((ipclite_atomic_uint32_t *)\n"
        "\t\t\t&ipclite->gl_lock_table->global_lock[idx], (IPCMEM_APPS+1), 0);\n\n"
        "\tif (owner != (IPCMEM_APPS+1)) {\n"
        "\t\tIPCLITE_LOG(ERR, \"ipclite atomic lock release failed,owner=%d\", owner-1);\n"
        "\t\treturn -EINVAL;\n"
        "\t}",
        "\tif (get_ipclite_feature(IPCLITE_CMPXCHG_LOCK)) {\n"
        "\t\towner = atomic_cmpxchg((ipclite_atomic_uint32_t *)\n"
        "\t\t\t\t&ipclite->gl_lock_table->global_lock[idx], (IPCMEM_APPS+1), 0);\n"
        "\t\tif (owner != (IPCMEM_APPS+1)) {\n"
        "\t\t\tIPCLITE_LOG(ERR, \"ipclite atomic lock release failed,owner=%d\", owner-1);\n"
        "\t\t\treturn -EINVAL;\n"
        "\t\t}\n"
        "\t} else {\n"
        "\t\towner = atomic_fetch_and(~(1<<IPCMEM_APPS),\n"
        "\t\t\t(ipclite_atomic_uint32_t *)&ipclite->gl_lock_table->global_lock[idx]);\n"
        "\t\tif (!((1<<IPCMEM_APPS) & owner)) {\n"
        "\t\t\tIPCLITE_LOG(ERR, \"idx %d is not acquired by current core\", idx);\n"
        "\t\t\treturn -EINVAL;\n"
        "\t\t}\n"
        "\t}",
        "ipclite_global_spin_unlock",
    )

    n += patch(
        src,
        "\tif (ipclite->gl_lock_table->global_lock[idx] == (core_id+1)) {\n"
        "\t\tatomic_set((ipclite_atomic_uint32_t *)\n"
        "\t\t\t&ipclite->gl_lock_table->global_lock[idx], 0);\n"
        "\t\tIPCLITE_LOG(LOW, \"Ipclite Bust for atomic lock successful\");\n"
        "\t}",
        "\tif (get_ipclite_feature(IPCLITE_CMPXCHG_LOCK)) {\n"
        "\t\tif (ipclite->gl_lock_table->global_lock[idx] == (core_id+1)) {\n"
        "\t\t\tatomic_set((ipclite_atomic_uint32_t *)\n"
        "\t\t\t\t&ipclite->gl_lock_table->global_lock[idx], 0);\n"
        "\t\t\tIPCLITE_LOG(LOW, \"Ipclite Bust for atomic lock successful\");\n"
        "\t\t}\n"
        "\t} else {\n"
        "\t\tif (ipclite->gl_lock_table->global_lock[idx] & (1<<core_id)) {\n"
        "\t\t\tatomic_set((ipclite_atomic_uint32_t *)\n"
        "\t\t\t\t&ipclite->gl_lock_table->global_lock[idx], 0);\n"
        "\t\t\tIPCLITE_LOG(LOW, \"Ipclite Bust for atomic lock successful\");\n"
        "\t\t}\n"
        "\t}",
        "ipclite_global_spin_bust",
    )

    n += patch(
        synx_c,
        "\t\t\tif (synx_util_is_merged_object(synx_obj))\n"
        "\t\t\t\trc = synx_native_signal_merged_fence(synx_obj, rc);\n"
        "\t\t\telse if (synx_util_get_object_status(synx_obj) ==\n"
        "\t\t\t\tSYNX_STATE_ACTIVE)\n"
        "\t\t\t\trc = synx_native_signal_fence(synx_obj, rc);\n"
        "\t\t\tmutex_unlock(&synx_obj->obj_lock);",
        "\t\t\tif (synx_util_is_merged_object(synx_obj))\n"
        "\t\t\t\trc = synx_native_signal_merged_fence(synx_obj, rc);\n"
        "\t\t\telse if (synx_util_get_object_status(synx_obj) ==\n"
        "\t\t\t\tSYNX_STATE_ACTIVE)\n"
        "\t\t\t\trc = synx_native_signal_fence(synx_obj, rc);\n"
        "\t\t\telse\n"
        "\t\t\t\trc = SYNX_SUCCESS;\n"
        "\t\t\tmutex_unlock(&synx_obj->obj_lock);",
        "synx_internal_wait stale rc when local fence already signaled",
    )

    print(f"tp_synx8975_fix: {n} changes applied in {synx_core}")


if __name__ == "__main__":
    main()
