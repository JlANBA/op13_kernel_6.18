# OnePlus 13 (SM8750 / PJZ110) — Linux 7.3.11 Kernel

Custom Linux **7.3.11** (Android 18 ACK) kernel build tree for **OnePlus 13 (`PJZ110` / SM8750 / ColorOS 17)**, bringing OnePlus 16 (`mods8975` / `soc8975`) techpacks & WALT, **BORE `7.1.0r2`**, **HMBird II (`sched_ext`)**, **MemComp (LZ4)**, **PTShare**, **AutoFDO**, **64KB CONTPTE**, **ART uffd GC fast-path**, **ADIOS**, **BBRv3**, **NoMount**, and official **KernelSU-LKM (`android18-7.3`)** to OnePlus 13.

> **Branch Overview**
> - `main`: Linux `6.18.71 LTS` (Full LTO)
> - `7.3.11`: Linux `7.3.11` (AutoFDO + BORE `7.1.0r2` + Rust Binder + PTShare)

---

## Key Features

- **Core Kernel**: Linux `7.3.11` (`android18-7.3`) + AutoFDO (`perf/kernel.afdo`) + Rust Binder (`CONFIG_ANDROID_BINDER_IPC_RUST=y`) + PTShare (`CONFIG_PTSHARE=y`)
- **Scheduler**:
  - **BORE `7.1.0r2`** burst-oriented interactive scheduler
  - **OnePlus 16 (`soc8975`) WALT** + **HMBird II (`oplus_bsp_sched_ext`)** with full Linux 7.3 BPF verifier & CO-RE compatibility (`scx_bpf_cpu_rq`, `int on_cpu`, `rq->idle` trusted outside RCU, static subprog stack-arg fallback)
- **Memory & Storage**:
  - **MemComp (LZ4)** in-memory page compression (direct LZ4 fast-path + per-VMA lock fault path) + **`zsmalloc` per-CPU deferred free batching** + MGLRU batched young-PTE clear
  - **64KB CONTPTE** proactive compaction (`vm.compact_target_order=4`)
  - **ART userfaultfd GC** fast-path (`UFFD_FEATURE_SIGBUS` + write-fault bypass) & **128KB exec fault-around**
  - **ADIOS** I/O scheduler, **BBRv3**, **NoMount**, per-CPU bio cache, **epoll** batch copy & **AF_UNIX** no-SCM fast-path
- **OnePlus 16 (`mods8975`) Techpacks & SM8750 Fixes**:
  - `synx-core`: restored `IPCLITE_CMPXCHG_LOCK` & fixed stale `synx_internal_wait` return code (eliminates stock camera first-open crash & `cvp_hfi` WARN)
  - `dsp-kernel`: restored SM8750 CDSP `current->comm` / `memlen` & `sys_unsigned_tg_enable` guard (fixes Camera2/CameraX third-party QR scan freeze)
  - `graphics-kernel`: M16 Adreno 830 ARC GPU undervolt (`chaos_gpu_uv`) with automatic GMU/hwsched fault rollback
  - `securemsm-kernel`: explicit `WQ_PERCPU` on `qcrypto_seq_response_wq` (zero Linux 7.3 workqueue warnings)
  - `qcacld-3.0`: `FORTIFY_SOURCE` array-bound fixes in `lim_api.c`
- **Root & Packaging**:
  - Official **KernelSU-LKM (`android18-7.3_kernelsu.ko`)** built with two-pass empty `__versions`, `check_symbol` verification, and unsigned ELF for `ksuinit`
  - Bilingual (`zh`/`en`) AnyKernel3 flashable zips (`Clean` and `KSU-LKM`) with Recovery-flash guard, AVB2 footer preservation, and automatic `init_boot` patching
  - Strict `k618_stage_crc --strict` (0 differ, 0 missing) and 491/491 module split-BTF alignment (`mismatch=0`)

---

## Build

```bash
# Full end-to-end build & packaging (Clean + KSU-LKM dual-track)
OP13_WALT_8975=1 JOBS=$(nproc) bash scripts/build_all_7311.sh

# Repack only (skip external module compilation)
OP13_WALT_8975=1 JOBS=$(nproc) bash scripts/build_all_7311.sh --skip-compile
```

Outputs under `out/boot-release/`:
- `AnyKernel3-OP13-7.3.11-Clean.zip`
- `AnyKernel3-OP13-7.3.11-KSU-LKM.zip`
- `boot-full.img` / `boot-fasttest-ksu.img`

---

## Credits & Acknowledgments / 鸣谢

- **[JiaqiLi404/android_kernel_618_for_sm8550](https://github.com/JiaqiLi404/android_kernel_618_for_sm8550)** — SM8550 mainline/ACK bring-up methodology and boot-image driver layer architecture
- **[palazik/op13_kernel_6.18](https://github.com/palazik/op13_kernel_6.18)** — OnePlus 13 Linux 6.18 bring-up, `k618_load` / `k618_umh`, MemComp integration, and upstream SM8750 fixes
- **[walunt236/op13_kernel_6.18](https://github.com/walunt236/op13_kernel_6.18)** — ARM64 CONTPTE 64KB, ART uffd GC, `zsmalloc` per-CPU deferred free batch, `chaos_gpu_uv`, and performance micro-optimizations
- **[UserCrazyLove/op13_kernel_7.3](https://github.com/UserCrazyLove/op13_kernel_7.3)** — OnePlus 13 Linux 7.3.11 bring-up, PTShare, AutoFDO, HANS, and 7.3 module adaptation foundation
- **[OnePlusOSS](https://github.com/OnePlusOSS)** — SM8750 / SM8850 / SM8975 kernel & module sources (including OnePlus 16 native `sched_ext` & `hans`)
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

GPL-2.0 — see [LICENSE](LICENSE).
