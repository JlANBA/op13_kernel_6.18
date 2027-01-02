# OnePlus 13 · Linux 7.3.11 (Flashable + Official KernelSU LKM)

A customized Linux **7.3.11** (Android 18 ACK) kernel tree for the **OnePlus 13** (Snapdragon 8 Elite, SM8750 / `PJZ110`), built on [UserCrazyLove/op13_kernel_7.3](https://github.com/UserCrazyLove/op13_kernel_7.3) and [palazik/op13_kernel_6.18](https://github.com/palazik/op13_kernel_6.18) with **OnePlus 16 (`mods8975` / `soc8975`) techpacks & WALT**, **AutoFDO**, **BORE `7.1.0r2`**, **HMBird II (`sched_ext`)** with full Linux 7.3 BPF verifier & CO-RE compatibility, **Pure Rust Binder**, **PTShare**, **MemComp (direct LZ4 + per-VMA lock + `zsmalloc` per-CPU deferred free)**, **64KB CONTPTE**, **ART uffd GC fast-path**, **ADIOS**, **BBRv3**, **NoMount**, **live GPU ARC undervolting**, **491/491 split-BTF alignment**, and **official KernelSU-LKM (`android18-7.3`)** with bilingual AnyKernel3 packaging.

> **Branch Overview**
> - `main`: Linux `6.18.71 LTS` (Clang Full LTO + AutoFDO)
> - `7.3.11`: Linux `7.3.11` (ACK `android18-7.3` + AutoFDO + BORE `7.1.0r2` + Rust Binder + PTShare)

| | |
|:--|:--|
| **Device** | OnePlus 13 (SM8750 / `PJZ110`) |
| **Tested ROM** | ColorOS 17 (`PJZ110_17.0.2.300` / `301`) |
| **Kernel** | ACK `android18-7.3` **`7.3.11`** (`7.3.11-android18-0-geeb97cbfb69f-ab20261231-4k`), built with LLVM 22 + **AutoFDO** (`perf/kernel.afdo`) |
| **Root & VFS** | Clean kernel + matched official [KernelSU](https://github.com/tiann/KernelSU) out-of-tree LKM (`android18-7.3_kernelsu.ko`, two-pass empty `__versions`, unsigned ELF) + built-in [NoMount](https://github.com/maxsteeel/nomount) (`CONFIG_NOMOUNT=y`) |
| **Memory** | `memcomp` (`CONFIG_MEMCOMP=y`, direct LZ4 fast-path + per-VMA lock fault path) + **`zsmalloc` per-CPU deferred free batching** + **PTShare** (`CONFIG_PTSHARE=y`) + **64KB CONTPTE** proactive compaction + **ART uffd GC** fast-path + **128KB exec fault-around** + MGLRU batched young-PTE clear |
| **Scheduler** | **OnePlus 16 (`soc8975`) WALT** + **BORE `7.1.0r2`** + **HMBird II (`sched_ext`)** (`oplus_bsp_sched_ext.ko`) with full Linux 7.3 BPF verifier & CO-RE compatibility |
| **IPC & Freezer** | Pure **Rust Binder** (`CONFIG_ANDROID_BINDER_IPC_RUST=y`) + **ColorOS 17 native HANS** (`oplus_sys_hans.ko`) |
| **I/O & Network** | **ADIOS** I/O scheduler + native per-CPU bio cache + **BBRv3** + batched `epoll` `copy_to_user` + `af_unix` zero-SCM fast-path |
| **Add-on Module** | Compatible with **`6.18-Kernel-Addon` `v4.2+`** (ColorOS Liquid Glass COUI WebUI, `op13-cvchg`, `uvctl`, `k618_wakeup`, live GPU ARC UV, and automatic `oplusHmbirdBpfManager` startup on Linux `7.3.*`) |
| **Boot Image** | Directly flashable `boot-full.img` (ZSTD initramfs < 96 MB with stock AVB properties) & bilingual (`zh`/`en`) AnyKernel3 zips (`Clean` / `KSU-LKM`, Android Kernel Flasher only) |
| **Upstream & Credits** | [UserCrazyLove/op13_kernel_7.3](https://github.com/UserCrazyLove/op13_kernel_7.3), [palazik/op13_kernel_6.18](https://github.com/palazik/op13_kernel_6.18), [walunt236/op13_kernel_6.18](https://github.com/walunt236/op13_kernel_6.18), [OnePlusOSS](https://github.com/OnePlusOSS), [nakixii/memcomp](https://github.com/nakixii/memcomp), [firelzrd](https://github.com/firelzrd), [tiann/KernelSU](https://github.com/tiann/KernelSU), [aapplle](https://github.com/aapplle) |

---

## What this branch changes over upstream

- **Full Linux 7.3 HMBird II (`sched_ext`) compatibility** — resolves all five Linux 7.3 kernel/BPF verifier incompatibilities that previously prevented ColorOS 17's `oplusHmbirdBpfManager` from loading HMBird II scenes:
  1. **491/491 module split-BTF alignment (`mismatch=0`)**: keeps `CONFIG_CMDLINE="$GKI_CMDLINE"` unchanged across the embedded-initramfs relink step with pre/post `vmlinux .BTF` SHA-256 verification so `oplus_bsp_sched_ext.ko` and all 490 other modules match `vmlinux` BTF identically.
  2. **Legacy kfunc compatibility (`scripts/stage_sched_7311.sh`)**: exports `scx_bpf_cpu_rq` and 6.18-compatible plain-flag DSQ kfuncs (`hb_bpf_find_user_dsq`, `hb_bpf_dsq_next_task`, `hb_bpf_dsq_first_task`).
  3. **BPF CO-RE `task_struct.on_cpu` ABI (`include/linux/sched.h`)**: restores `int on_cpu` (4-byte signed) matching the precompiled `libhmbirdm.so` BPF programs (verified across all 78 kfuncs and 38 CO-RE fields).
  4. **Linux 7.3 BPF verifier compatibility (`kernel/bpf/verifier.c`)**: allows 6.18-style unmarked module kfuncs, treats `rq->idle` as trusted outside RCU CS, and returns `-EINVAL` (instead of `-EFAULT`) in `btf_check_func_arg_match()` for non-global `static` subprogs so `check_func_call()` falls back to legacy stack-arg verification.
  5. **ColorOS 17 init service compatibility**: Add-on `v4.2+` automatically starts `oplusHmbirdBpfManager` when `uname -r` is `7.3.*` (ColorOS 17's stock `.rc` only matched `6.12`/`6.18`). *(Proprietary userspace plugins such as `libhmbirdm.so` and scene XMLs are NOT included in this repository or open-source releases.)*
- **BORE `7.1.0r2` + OnePlus 16 (`soc8975`) WALT** — combines Burst-Oriented Response Enhancer `7.1.0r2` with OnePlus 16's `soc8975` WALT scheduler and HMBird II.
- **Memory & MemComp stack** — ships `memcomp` (`CONFIG_MEMCOMP=y`, direct LZ4 fast-path + per-VMA lock fault path), **PTShare** (`CONFIG_PTSHARE=y`), **`zsmalloc` per-CPU deferred free batching** (`06-zsmalloc-percpu-deferred-free-batch.patch`, class-grouped lock coalescing + `kmem_cache_free_bulk`), **64KB CONTPTE** proactive compaction (`vm.compact_target_order=4`), **ART `userfaultfd` GC** fast-path (`UFFD_FEATURE_SIGBUS` + write-fault bypass), **128KB exec fault-around**, and Linux 7.3 native MGLRU batched young-PTE clearing & lockless `page_ref_add_unless_zero`.
- **OnePlus 16 (`mods8975`) Techpacks & SM8750 Fixes**:
  - **`synx-core`**: restores `IPCLITE_CMPXCHG_LOCK` and fixes stale `synx_internal_wait` return code (eliminates stock camera first-open crash and `cvp_hfi` WARN).
  - **`dsp-kernel`**: restores SM8750 CDSP `current->comm` / `memlen` handling and `sys_unsigned_tg_enable` guard (fixes Camera2/CameraX third-party QR scan freeze).
  - **`graphics-kernel`**: integrates live Adreno 830 ARC GPU undervolting (`chaos_gpu_uv`) with automatic GMU/hwsched fault rollback.
  - **`securemsm-kernel`**: adds explicit `WQ_PERCPU` to `qcrypto_seq_response_wq` (`qcrypto.c`), eliminating the Linux 7.3 `alloc_workqueue_va` WARN at boot.
  - **`qcacld-3.0`**: fixes `FORTIFY_SOURCE` array-bound issues in `lim_api.c`.
- **Rock-solid `7.3.11` boot & packaging pipeline (`scripts/build_all_7311.sh`, `scripts/build_ak3_7311.sh`)**:
  - Aligns `DROP` list (`qcom-dload-mode`, `qcom_dynamic_ramoops`, `qcom_wdt_core`, `gh_virt_wdt`), full 45-entry `late-extras.list`, boot load-order assertion, strict `k618_stage_crc --strict` (491 modules, 28,642 imports, 0 differ, 0 missing), and `vmlinux.symvers` + `IKCFG_ST` + `.BTF` SHA-256 guards.
  - Builds official `android18-7.3_kernelsu.ko` using two-pass empty `__versions`, `check_symbol` verification, and unsigned ELF output for `ksuinit`.
  - Produces bilingual (`zh`/`en`) AnyKernel3 zips matching the `main` (`6.18`) template with Recovery-flash guard, AVB2 footer preservation, automatic `init_boot` patching (`ksud boot-patch --partition init_boot --kmi android18-7.3 --flash`), and optional Add-on installation.

---

## Features

Everything below is verified working on OnePlus 13 (`PJZ110`) running ColorOS 17:

- **Display & Touch** — OnePlus 13 native display driver (`msm_drm`) with OnePlus display extension: 120Hz LTPO, brightness, AOD, and full-screen AOD
- **GPU** — Adreno 830 with `msm-adreno-tz` scaling, screenshots, screen effects, and live ARC GPU undervolting (`chaos_gpu_uv`)
- **Camera & Video** — stock camera photos/video/flashlight, Camera2/CameraX third-party QR scan, hardware encode/decode, screen recording, Dolby Vision, face unlock
- **Connectivity** — 5G/LTE SIM, mobile data, Wi-Fi 7 (`qca_cld3_peach_v2`), Bluetooth, USB/wireless ADB
- **Fingerprint** — under-display ultrasonic fingerprint (FOD)
- **Scheduler** — OnePlus 16 (`soc8975`) WALT + BORE `7.1.0r2` + HMBird II (`sched_ext`) + OnePlus `sched_assist` / `frame_boost`
- **Memory** — `memcomp` (direct LZ4 + per-VMA lock) + `zsmalloc` per-CPU deferred free batching + PTShare + 64KB CONTPTE + ART uffd GC
- **IPC & Freezer** — Pure Rust Binder + ColorOS 17 native HANS (`oplus_sys_hans`)
- **Battery & Charging** — `oplus_chg_v2` gauge/fast charging, deep SoC sleep (`s2idle`), and full Add-on `v4.2+` support (`cvchg`, `uvctl`, `k618_wakeup`)
- **Root** — matched official KernelSU-LKM (`android18-7.3_kernelsu.ko`) + built-in NoMount (`CONFIG_NOMOUNT=y`)

---

## Notes & compatibility

- **ColorOS RAM Expansion ("内存拓展")**: this kernel uses built-in **`memcomp`** (`CONFIG_MEMCOMP=y`, direct in-RAM LZ4 compression) instead of UFS ZRAM swap, so ColorOS's system RAM Expansion toggle is unavailable by design while in-RAM compression runs faster with zero UFS wear.
- **HMBird II on Linux `7.3.11`**: ColorOS 17's stock init `.rc` only auto-starts `oplusHmbirdBpfManager` on `6.12`/`6.18` kernels. Install the Add-on module (`v4.2+`) or start `oplusHmbirdBpfManager` on boot if you use HMBird II.
- **GPU Undervolt (`chaos_gpu_uv`)**: stick to conservative 1–2 step reductions (e.g. `1100MHz: 432->320`) on `7.3.11`; overly aggressive 4-step reductions can trigger hard SoC bus hangs under sustained Camera + GPU load before software rollback can fire.

---

## Installing

Always back up your stock `boot` and `init_boot` partitions first.

1. **Test first (lossless, from RAM):**
   ```bash
   adb reboot bootloader
   fastboot boot out/boot-release/boot-fasttest-ksu.img
   ```
2. **Flash via AnyKernel3 (Android Kernel Flasher only — Recovery flashing is disabled):**
   - `AnyKernel3-OP13-7.3.11-KSU-LKM.zip` — flashes `Image` to `boot`, patches & flashes your active `init_boot` with matched official `android18-7.3_kernelsu.ko`, and installs the Open-Source Add-on module.
   - `AnyKernel3-OP13-7.3.11-Clean.zip` — flashes the clean `Image` to `boot` only (leaves `init_boot` untouched).
3. **Or flash manually via `fastboot`:**
   ```bash
   fastboot flash boot out/boot-release/boot-full.img
   ```
   For official KernelSU-LKM root, patch your stock `init_boot.img` with `out/ksu-lkm/android18-7.3_kernelsu.ko` using KernelSU Manager (or `ksud boot-patch -b init_boot.img -m android18-7.3_kernelsu.ko`) and flash `init_boot`.

---

## Reporting problems

Capture logs from the running phone with root:

```bash
adb shell "su -c 'dmesg'" > dmesg.txt
adb shell "su -c 'logcat -b all -d -v threadtime'" > logcat.txt
```

If the device hangs or reboots during boot, force-restart with Power + Volume Up and check `pstore`:

```bash
adb shell "su -c 'cat /sys/fs/pstore/console-ramoops*'" > pstore.txt
```

---

## Notable 7.3.11 fixes

| Area | Problem on 7.3.11 | Fix |
|:--|:--|:--|
| Boot stability | Missing watchdog/dload drops (`qcom_wdt_core`, `gh_virt_wdt`, `qcom-dload-mode`, `qcom_dynamic_ramoops`) & incomplete `late-extras.list` caused 25.6s reset | Aligned `scripts/build_all_7311.sh` with upstream `DROP` + 45-entry `late-extras.list` + strict CRC/load-order checks |
| Module split-BTF | Changing `CONFIG_CMDLINE` during embedded-initramfs relink shifted `vmlinux .BTF` type IDs, causing `Kernel module BTF mismatch` (`-22`) | Kept `CONFIG_CMDLINE="$GKI_CMDLINE"` identical across relink + added `.BTF` SHA-256 guard (`491/491` modules `mismatch=0`) |
| HMBird II (`sched_ext`) | Linux 7.3 removed `scx_bpf_cpu_rq`, shrank `task_struct.on_cpu` to `u8`, and tightened BPF kfunc/RCU/static-subprog verifier rules | Restored `scx_bpf_cpu_rq` + `int on_cpu` + targeted 7.3 BPF verifier compat (`05-hmbird-7311-compat-and-mm-opts.patch`) |
| Camera / QR Scan | OnePlus 16 `synx-core` (`IPCLITE_CMPXCHG_LOCK` / stale wait rc) & `dsp-kernel` CDSP `comm`/`memlen`/`sys_unsigned_tg_enable` broke SM8750 Camera/QR | Restored SM8750 compatibility in `synx-core` and `dsp-kernel` |
| Workqueue WARN | Linux 7.3 warns on `alloc_workqueue()` without `WQ_PERCPU` or `WQ_UNBOUND` (`qcrypto_seq_response_wq`) | Added explicit `WQ_PERCPU` in `securemsm-kernel/crypto-qti/qcrypto.c` |
| KernelSU-LKM | `ksuinit` rejected `android18-7.3_kernelsu.ko` when `__versions` was non-empty or module was signed | Built via two-pass empty `__versions`, `check_symbol`, and unsigned ELF |

---

## Building

```bash
# Full end-to-end build & packaging (Clean + KSU-LKM dual-track)
OP13_WALT_8975=1 JOBS=$(nproc) bash scripts/build_all_7311.sh

# Repack only (skip external module compilation)
OP13_WALT_8975=1 JOBS=$(nproc) bash scripts/build_all_7311.sh --skip-compile
```

Outputs under `out/boot-release/`:

| Output | Contents |
|:--|:--|
| `AnyKernel3-OP13-7.3.11-KSU-LKM.zip` | Flashable AnyKernel3 zip (`boot` + auto-patched `init_boot` with official `android18-7.3_kernelsu.ko` + Open-Source Add-on) |
| `AnyKernel3-OP13-7.3.11-Clean.zip` | Clean flashable AnyKernel3 zip (`boot` only) |
| `boot-full.img` | Directly flashable boot image (`Image` + ZSTD driver layer, < 96 MB) |
| `boot-fasttest-ksu.img` | Fastboot-bootable KSU test image (`fastboot boot`) |
| `crc.txt` | Strict module symbol CRC audit (`491` modules, `0` differ, `0` missing) |

---

## Credits & Acknowledgments / 鸣谢

- **[JiaqiLi404/android_kernel_618_for_sm8550](https://github.com/JiaqiLi404/android_kernel_618_for_sm8550)** — SM8550 mainline/ACK bring-up methodology and boot-image driver layer architecture
- **[palazik/op13_kernel_6.18](https://github.com/palazik/op13_kernel_6.18)** — OnePlus 13 Linux 6.18 bring-up, `k618_load` / `k618_umh`, MemComp integration, and upstream SM8750 fixes
- **[walunt236/op13_kernel_6.18](https://github.com/walunt236/op13_kernel_6.18)** — ARM64 CONTPTE 64KB, ART uffd GC, `zsmalloc` per-CPU deferred free batch, `chaos_gpu_uv`, and performance micro-optimizations
- **[UserCrazyLove/op13_kernel_7.3](https://github.com/UserCrazyLove/op13_kernel_7.3)** — OnePlus 13 Linux 7.3.11 bring-up, PTShare, AutoFDO, HANS, and 7.3 module adaptation foundation
- **[OnePlusOSS](https://github.com/OnePlusOSS)** — SM8750 / SM8850 / SM8975 kernel & module sources (including OnePlus 16 native `sched_ext` & `hans`)
- **[LineageOS/android_kernel_oneplus_sm8650-modules](https://github.com/LineageOS/android_kernel_oneplus_sm8650-modules)** — OnePlus display extension reference
- **[firelzrd](https://github.com/firelzrd)** & **[CachyOS/kernel-patches](https://github.com/CachyOS/kernel-patches)** — BORE Scheduler (`7.1.0r2`) and ADIOS I/O Scheduler
- **[nakixii/memcomp](https://github.com/nakixii/memcomp)** — In-memory compressed page backend (`CONFIG_MEMCOMP`)
- **[tiann/KernelSU](https://github.com/tiann/KernelSU)** — Official KernelSU-LKM & `ksud`
- **[maxsteeel/nomount](https://github.com/maxsteeel/nomount)** — Built-in zero-mount VFS redirection (`CONFIG_NOMOUNT`)
- **[aapplle](https://github.com/aapplle)** — Open-source `op13-cvchg` & `op13-battery-unlock` (`uvctl`) integrated into the Add-on module
- **[luckyzyx/LuckyTool](https://github.com/luckyzyx/LuckyTool)** & **[ItosEO/COUI-Kit](https://github.com/ItosEO/COUI-Kit)** — ColorOS Liquid Glass COUI WebUI design & palette references
- **osm0sis** — AnyKernel3
- **Qualcomm** & **Google** — SoC/techpack drivers and Android Common Kernel (ACK)

---

## License

GPL-2.0, like the kernel sources it builds. See [LICENSE](LICENSE).
