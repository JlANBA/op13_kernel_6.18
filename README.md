# OnePlus 13 · Linux 6.18 LTS (Flashable + Official KernelSU LKM Fork)

A customized fork of [palazik/op13_kernel_6.18](https://github.com/palazik/op13_kernel_6.18) porting Google's Android Common Kernel **6.18.71 LTS** to the **OnePlus 13** (Snapdragon 8 Elite, SM8750 / `sun`), configured for **direct `fastboot flash boot`**, **Clang Full LTO + AutoFDO**, **official KernelSU LKM**, **standard GKI naming**, **OnePlus 16 native 6.18 HMBird II (`sched_ext`) & ColorOS 17 HANS**, **BORE 7.1.0r2**, **Pure Rust Binder**, **`memcomp` (direct LZ4 + NEON fast path)**, **built-in NoMount v2.4.1**, **fgetpriority**, **live GPU ARC undervolting**, **background wakeup coalescer**, **cellular `rmnet_shs` QMI leak fix**, **gamepad force-feedback**, and an **open-source 6.18/7.3 Kernel Add-on Module (`v4.2`) with ColorOS Liquid Glass COUI WebUI**.

**Status:** built on ACK **`android17-6.18-lts` (6.18.71)** with LLVM 22 (**Clang Full LTO + Oryon AutoFDO**, `OP13_PERF=1`, `OP13_MEMCOMP=1`, single-SoC SM8750 stripping `NR_CPUS=8`, ARM64 `HAVE_STATIC_CALL` + `runtime-const` + LRCPC `ldapr`, `-O3` including EROFS/Unix-Socket/Looper, batched `epoll` `copy_to_user`, `af_unix` zero-SCM fast path, ADIOS `4.0.0-rc1`, BBRv3 + `fq`, `-d SLUB_DEBUG`, `-d MEM_ALLOC_PROFILING`, `-d DAMON_*`, built-in VM/MGLRU/mTHP/TCP/printk defaults, and flashable AVB footer + built-in `CONFIG_CMDLINE`). Tested on **ColorOS 17 (`PJZ110_17.0.2.300/301`)** with Kernel Flasher AK3 + direct `fastboot flash boot`, normal reboots, gaming stability, and official KernelSU LKM root.

| | |
|:--|:--|
| **Device** | OnePlus 13 (SM8750 / `PJZ110`) |
| **Tested ROMs** | ColorOS 16.0.10 CN and ColorOS 17 (`PJZ110_17.0.2.300` / `301`) |
| **Kernel** | ACK `android17-6.18-lts` **`6.18.71`** (`6.18.71-android17-0-gc22205f6c5bc-ab20261209-4k`), built with LLVM 22 (**Full LTO + AutoFDO**, `OP13_PERF=1 OP13_MEMCOMP=1`) |
| **Root & VFS** | Clean kernel + matched official [KernelSU](https://github.com/tiann/KernelSU) out-of-tree LKM (`0225fe27`, `android17-6.18_kernelsu.ko`) + built-in [NoMount](https://github.com/maxsteeel/nomount) **`v2.4.1`** (`76dd5490`, `CONFIG_NOMOUNT=y`) + [fgetpriority](https://github.com/aerath-stuff/fgetpriority) (`a019fca`) |
| **Memory** | `memcomp` (`CONFIG_MEMCOMP=y`, **direct LZ4 + NEON fast path**, `ZRAM=n`, `ZSWAP=n`) with per-VMA lock fault path, 64B same-fill scan, ARM64 `contpte` 64K PCP & `uffd-gc` fast path, `-O3`, and RAM-adaptive `watermark_scale_factor` (`12G→80 / 16G→100 / 24G→80`) |
| **Scheduler** | Qualcomm WALT + **BORE `7.1.0r2`** + **OnePlus 16 official native 6.18 HMBird II (`sched_ext`)** (`oplus_bsp_sched_ext.ko`) & `hmbird` cpufreq governor |
| **IPC & Freezer** | Pure **Rust Binder** (VIP queue, split `Process::threads` lock, HANS bridge, RBTree node cache, `-Copt-level=3`) + **OnePlus 16 native 6.18 HANS** (`oplus_sys_hans.ko`) |
| **Add-on Module** | Open-source **`6.18-Kernel-Addon` `v4.1`** (ColorOS Liquid Glass COUI WebUI, `op13-cvchg v2.6.0-beta.1` with native `cvchg.ko`, `uvctl v13.0.0`, `k618_wakeup` `<25ms` `/dev/input` screen-on LPM restore + timerslack coalescer + zero-overhead WALT/uclamp guard, live GPU ARC undervolting control, thermal relax) |
| **Boot Image** | Directly flashable `boot-full.img` (ZSTD initramfs < 96 MB with stock AVB properties) & dual AnyKernel3 zips (`scripts/build_ak3.sh`, Android Kernel Flasher only) |
| **Upstream & Credits** | [palazik/op13_kernel_6.18](https://github.com/palazik/op13_kernel_6.18), [walunt236/op13_kernel_6.18](https://github.com/walunt236/op13_kernel_6.18), [UserCrazyLove/op13_kernel_6.18](https://github.com/UserCrazyLove/op13_kernel_6.18), [OnePlusOSS](https://github.com/OnePlusOSS), [nakixii/memcomp](https://github.com/nakixii/memcomp), [firelzrd/bore-scheduler](https://github.com/firelzrd/bore-scheduler), [aapplle](https://github.com/aapplle), [luckyzyx/LuckyTool](https://github.com/luckyzyx/LuckyTool) |

## What this fork changes over upstream

- **OnePlus 16 (`SM8975`) official native 6.18 HMBird II (`sched_ext`)** — enables `CONFIG_SCHED_CLASS_EXT=y` and integrates OnePlus 16's official native Linux 6.18 `oplus_bsp_sched_ext.ko` (`vendor_ext/oplus_bsp_sched_ext/`) with real 6.18 BTF kfuncs, all 28 `/proc/sys/hmbird_II/` sysctls, `hmbird` cpufreq governor (`SCHED_CPUFREQ_IOWAIT` flag isolation), and `fair.c` / WALT / `sched_assist` / `locking_strategy` SCX transition guards. Also mirrored standalone at [JlANBA/op13_hmbird_II_6.18](https://github.com/JlANBA/op13_hmbird_II_6.18). *(Proprietary userspace plugins such as `libhmbirdm.so` and scene XMLs are NOT included in this repository or releases.)*
- **OnePlus 16 (`SM8975`) official ColorOS 17 native 6.18 HANS freezer** — ports OnePlus 16's native 6.18 `oplus_sys_hans.ko` (`vendor_ext/oplus_sys_hans/`), providing full ColorOS 17 `ofreezer` `persistent` protocol compatibility and `g_skip_trans_binder_reply=1` support.
- **Linux 6.18.71 LTS with OnePlus 13 ABL `bootconfig` fix** — pins ACK `9a2b741e3933` + `stable/6.18.71.patch` (133 stable commits), fixes the 6.18.71 first-screen reboot caused by OnePlus 13 ABL leaving 4 trailing bytes after a NUL at offset 1726 (`xbc_init()` cleanly preserves valid `key=value` entries or zero-fills trailing junk while keeping upstream's `xbc_parse_tree()` check intact), and adds the 6.18.71 `nvmem` no-size guard for Qualcomm PMIC SDAM.
- **BORE `7.1.0r2` scheduler (`CONFIG_SCHED_BORE=y`)** — integrates [firelzrd/bore-scheduler](https://github.com/firelzrd/bore-scheduler) `7.1.0r2` rebased onto ACK 6.18 alongside Qualcomm WALT and OnePlus `sched_assist` / `frame_boost`.
- **Pure Rust Binder with Oplus HANS & performance patches** — enables Rust Binder with sync VIP work queue, split `Process::threads` lock, Oplus HANS vendor-hook bridge, RBTree node cache + 32-entry binary search, `-d RUST_OVERFLOW_CHECKS`, and Oryon `-Copt-level=3`.
- **`memcomp` compressed memory backend (direct LZ4 + NEON)** — integrates the 6.18 `memcomp` series (`CONFIG_MEMCOMP=y`, `ZRAM=n`, `ZSWAP=n`) using direct `LZ4_compress_default` / `LZ4_decompress_safe` fast path (`0015`) + ARM64 NEON acceleration, fast 64-byte same-fill zero scan (`0019`), per-VMA lock page-fault handling (`0020`), and `-O3` on `memcomp.o` / `zsmalloc.o`.
- **Clang Full LTO + AutoFDO & SM8750 ARM64 fast paths** — enables `LTO_CLANG_FULL=y` + `AUTOFDO_CLANG=y` (`tools/full_lto.py`, `perf/kernel.afdo`), single-SoC stripping (`NR_CPUS=8`, KVM/paravirt/MTE/pseudo-NMI/Landlock/SafeSetID/auditsyscall off while keeping full PAC/BTI/StackProtector/KPTI/SELinux), ARM64 `HAVE_STATIC_CALL` (Full-LTO safe with +/-128 MiB range pre-check & redundant-IPI fast-skip), local preempt `ldr`, direct `LRCPC ldapr`, and SM8750 `host_based_dcvs` GMU HFI guards.
- **Live GPU ARC Undervolting (`chaos_gpu_uv`)** — supports zero-reboot hot-reload Adreno 830 cmd-db ARC voltage step reduction with automatic 100% stock rollback on any GPU/GMU fault.
- **6.18 MM, FS, I/O, Net & ARM64 performance optimizations + built-in defaults** — includes `-O3` hot paths (including `fs/erofs`, `net/unix`, `eventpoll`/`timerfd`/`eventfd`), batched `epoll` `copy_to_user` (`0053`, up to 16× fewer ARM64 PAN toggles per `epoll_wait`), `af_unix` inline zero-SCM fast path (`0054`, accelerates Android `InputChannel` touch packets), kernel-wide ARM64 `runtime-const` (`0023`), `contpte` 64K PCP & compact (`0024`), `uffd-gc` fast path (`0025`), Oryon BBML2 no-abort linear mapping, SLUB per-CPU sheaves, Linux 7.0 `folio_zero_user` + `clear_pages()`, `vmalloc/vmap` `CONT_PTE`, MGLRU batched young-PTE clear + default `min_ttl_ms=1000`, `thp_anon=16K:always`, `madvise` per-VMA lock, F2FS verity large-folio batched read, Zygote RO PMD `ptshare` auto opt-in, **ADIOS `4.0.0-rc1`** I/O scheduler, **BBRv3 + `fq` + AccECN** + built-in low-latency TCP/VM/printk defaults, `-d SLUB_DEBUG`, `-d MEM_ALLOC_PROFILING`, `-d DAMON_*`, and `fw_devlink=on` + GDSC `GENPD_FLAG_NO_STAY_ON`.
- **Native OP13 `rmnet_shs` / `rmnet_perf` + 32 IPA mux channels** — fixes the ~24h mobile network drop (`shsusrd` QMI WDS client ID exhaustion / `SETUP_DATA_CALL 0xffff`) and raises `rmnet_ipa.c` `MAX_NUM_OF_MUX_CHANNEL` from `15` to `32` for ColorOS 17's 21 `rmnet` interfaces.
- **Standard GKI kernel name & real build date** — uses official GKI long format (`6.18.71-android17-0-gc22205f6c5bc-ab20261209-4k`) and sets `KBUILD_BUILD_TIMESTAMP` to the real English UTC build time.
- **Official KernelSU LKM + built-in NoMount v2.4.1 + fgetpriority** — builds matched official `android17-6.18_kernelsu.ko` (`0225fe27`, adapted for Full LTO `CONFIG_MODVERSIONS=n` and verified with KernelSU's `check_symbol` against `vmlinux`) via [`scripts/build_ksu_lkm.sh`](scripts/build_ksu_lkm.sh), and integrates [maxsteeel/nomount](https://github.com/maxsteeel/nomount) **`v2.4.1`** (`76dd5490`, `CONFIG_NOMOUNT=y`) + [aerath-stuff/fgetpriority](https://github.com/aerath-stuff/fgetpriority) (`a019fca`) + `tmpfs` xattr/POSIX ACL natively.
- **Full gamepad force-feedback (vibration)** — enables `CONFIG_JOYSTICK_XPAD_FF`, `CONFIG_JOYSTICK_XPAD_LEDS`, `CONFIG_HID_PID`, `CONFIG_LOGITECH_FF`, `CONFIG_LOGIRUMBLEPAD2_FF`, `CONFIG_HID_BETOP_FF`, `CONFIG_STEAM_FF`, and `CONFIG_HID_GOOGLE_STADIA_FF` alongside `INPUT_FF_MEMLESS`, `PLAYSTATION_FF`, `SONY_FF`, and `NINTENDO_FF`.
- **Open-Source 6.18/7.3 Kernel Add-on Module (`v4.2`) & AnyKernel3 packaging** — [`addon/k618_addon/`](addon/k618_addon/) provides an optional KernelSU module with a 120fps ColorOS Liquid Glass COUI WebUI (Monet dynamic colors, bottom dock, floating dialogs & popovers), bundling open-source [op13-cvchg](https://github.com/aapplle/op13-cvchg) (`v2.6.0-beta.1`, with kernel-matched native `cvchg.ko`), [op13-battery-unlock](https://github.com/aapplle/op13-battery-unlock) (`uvctl v13.0.0`), native `k618_wakeup` daemon (read-only `/dev/input` `ppoll()` `<25ms` screen-on `qcom_lpm` restore, background timerslack coalescing with Fluid Cloud/AOD/system/IM/hotspot/audio/screenshot exemptions, and zero-overhead read-before-write WALT/uclamp guard), live GPU ARC UV controls, RAM-adaptive `memcomp` / `watermark_scale_factor` / WALT / UFS / TCP BBRv3 tuning, and thermal relax. [`scripts/build_ak3.sh`](scripts/build_ak3.sh) builds Clean and KSU-LKM AnyKernel3 zips (Recovery flashing is intentionally blocked; flash inside Android via Kernel Flasher).

## Features

Everything below is supported on ColorOS 16 and 17:

- **Display and touch** — the OnePlus 13's own display driver with OnePlus' display extension: brightness, AOD and full-screen AOD
- **GPU** — Adreno 830, the OnePlus 13's GPU configuration, with GPU frequency scaling (`msm-adreno-tz`); screenshots and screen effects work
- **Video** — hardware encoding and decoding: screen recording, camera recording, video playback, Dolby Vision
- **Camera** — photos, video, flashlight, face unlock
- **Connectivity** — Cellular/5G SIM, mobile data, Wi-Fi, adb over USB
- **Fingerprint** — under-display fingerprint (FOD)
- **Scheduler** — Qualcomm WALT + BORE `7.0.6` + OnePlus 16 native 6.18 HMBird II (`sched_ext`), with OnePlus' `sched_assist`, `frame_boost` (`/proc/sys/fbg`), `oplus_network_game_first`, and CPU close loop
- **GEAS** — OnePlus' frame-aware performance controller for games, with its DDR and LLCC voting in the SoC's `bwmon` and `memlat` and its tuning files in `/proc/sys/geas`
- **Memory** — `memcomp` (`lz4` + NEON fast path) in-memory page compression and the UX memory pool (`uxmem_opt`) ColorOS 17 uses
- **Battery and charging** — normal `oplus_chg_v2` gauge/charging and deep SoC sleep (`aosd`/`cxsd`), plus optional Add-on `v4.0` (`cvchg v2.5.0`, `uvctl v13.0.0`, `k618_wakeup` coalescer & live GPU ARC UV)
- **Gamepad vibration** — full USB/Bluetooth HID & XPad force-feedback drivers built in
- **Root** — matched official KernelSU LKM (`android17-6.18_kernelsu.ko`) + built-in NoMount `v2.4.1` (`CONFIG_NOMOUNT=y`)

## Notes & compatibility

- **ColorOS RAM Expansion ("内存拓展")**: this kernel uses built-in **`memcomp`** (`CONFIG_MEMCOMP=y`, direct in-RAM LZ4 compression) and intentionally drops the conflicting `oplus_bsp_hybridswap_zram` UFS swap module. As a result, ColorOS's system **RAM Expansion** toggle (which writes swap pages to UFS flash) is unavailable by design, while in-RAM compression remains active and faster without UFS wear. You can adjust the compression cap and swappiness directly in **WebUI → Memory & Storage**.
- **KernelSU metamodule**: [NoMount](https://github.com/maxsteeel/nomount) **`v2.4.1`** (`76dd5490`) is built directly into the kernel (`CONFIG_NOMOUNT=y`); please keep your userspace NoMount module updated to `v2.4.1`. Both **NoMount** (zero-mount VFS redirection) and userspace metamodules like **`meta-overlayfs`** work natively on 6.18 LTS.
- **Gamepad vibration redirection**: to route Android system/game vibration to connected gamepads, enable Android's built-in setting:
  ```bash
  adb shell settings put system vibrate_input_devices 1
  ```

## Installing

Always back up your stock `boot` and `init_boot` partitions first.

1. **Test first (lossless, from RAM):**
   ```bash
   adb reboot bootloader
   fastboot boot boot-full.img
   ```
2. **Flash via AnyKernel3 (Android Kernel Flasher only — Recovery flashing is disabled):**
   - `AnyKernel3-OP13-*-KSU-LKM.zip` — flashes `Image` to `boot` **and** automatically patches & flashes your active `init_boot` with the matched official KernelSU LKM (`android17-6.18_kernelsu.ko`).
   - `AnyKernel3-OP13-*-Clean.zip` — flashes the clean `Image` to `boot` only (leaves `init_boot` untouched).
   - `6.18-Kernel-Addon-*-OpenSource-KSU.zip` *(optional)* — flash in KernelSU Manager for the COUI WebUI, native `cvchg.ko` fast charging, `uvctl` battery unlock, and daily WALT/MM/I/O/TCP tuning.
3. **Or flash manually via `fastboot`:**
   ```bash
   fastboot flash boot boot-full.img
   ```
   For official KernelSU LKM root, patch your stock `init_boot.img` with the matched `android17-6.18_kernelsu.ko` using the official KernelSU Manager (or `ksud boot-patch -b init_boot.img -m android17-6.18_kernelsu.ko`) and flash `init_boot`.

## Reporting problems

Logs from the running phone, with root:

```bash
adb shell "su -c 'logcat -b all -d -v threadtime'" > logcat.txt
adb shell "su -c 'dmesg'" > dmesg.txt
```

If the phone hangs or never finishes booting, restart it with Power + Volume Up and boot your normal kernel, then save the 6.18 kernel's log if it survived the restart:

```bash
adb shell "su -c 'cat /sys/fs/pstore/console-ramoops*'" > log.txt
```

For boot problems the regular image can't log, the bring-up logger can be built in: run the workflow with `logger` checked (`gh workflow run build.yml -f logger=true`). It keeps the whole boot's log in RAM across a Power + Volume Up restart, dumps the stuck tasks if Android hasn't started after 60 seconds, and holds restarts and panics on the current screen so the log isn't lost. In that log, `op13:` lines show where the boot got stuck, and `k618_load:` lines show which driver was loading.

## How it works

Drivers built for a 6.6 kernel can't load on 6.18, so most of the work is rebuilding the phone's drivers (over 660 of them) for 6.18. Every build checks each driver's imports against the module that provides them.

1. **Kernel** — Google's ACK 6.18.70 LTS, with the hooks and 6.6 behaviour the vendor drivers rely on ([`tools/prep_common.sh`](tools/prep_common.sh)) and its configuration ([`tools/config_gki.sh`](tools/config_gki.sh)).
2. **SoC drivers** — clocks, pin control, interconnects, power, IOMMU, storage, USB, PCIe and more, from OnePlus' SM8850 (OnePlus 15) kernel tree, which also covers the SM8750. Adapted to 6.18 following the Xiaomi 13 Pro port ([`scripts/build_soc.sh`](scripts/build_soc.sh), [`configs/op13_overrides.bzl`](configs/op13_overrides.bzl)).
3. **Qualcomm techpacks** — display, GPU, DSPs, secure world and other multimedia drivers ([`scripts/build_tp.sh`](scripts/build_tp.sh), [`scripts/tp_op13_fix.py`](scripts/tp_op13_fix.py)).
4. **OnePlus drivers** — built from OnePlus' own build definitions: the OnePlus 13's sources first, OnePlus 16's native 6.18 sources for `oplus_bsp_sched_ext` (HMBird II) and `oplus_sys_hans` (HANS), and OnePlus 15's for anything that doesn't build from OP13, with the 6.18 API changes applied ([`scripts/build_vendor.sh`](scripts/build_vendor.sh), [`scripts/build_walt.sh`](scripts/build_walt.sh), [`scripts/vendor_fix618.py`](scripts/vendor_fix618.py), [`scripts/oplus_fix.py`](scripts/oplus_fix.py)). The display driver is the OnePlus 13's own, with OnePlus' extension ([`scripts/build_display.sh`](scripts/build_display.sh)).
5. **Boot image** ([`scripts/build_bootimg.sh`](scripts/build_bootimg.sh)) — the drivers and their load lists are packed into the kernel as an extra ZSTD-compressed initramfs, unpacked after the phone's own ramdisks. They replace the 6.6 drivers without changing `vendor_boot`, `init_boot` or `vendor_dlkm`, which is why a single `fastboot boot` can run the whole kernel. A small loader (`k618_load`) loads the second-stage drivers right after the first stage.

The phone's stock device tree (in `vendor_boot`) stays in use, so every driver has to match OnePlus' SM8750 device tree.

### Notable fixes

| Area | Problem on 6.18 | Fix |
|:--|:--|:--|
| Display | The DRM device wouldn't open: 6.12+ requires drivers to declare unsigned file offsets | Declared in the OnePlus 13 driver (test-66) |
| GPU | Through shmem, ColorOS' per-app memory limits refused large GPU buffers: black screenshots, Telegram and AOD artifacts | KGSL uses its own page pools, as the OnePlus 13 configures it (test-68) |
| Video | 6.18's videobuf2 refuses buffer queues without a lock, so every codec open failed and Android fell back to software codecs | The video driver's metadata queues get a lock (test-68) |
| Scheduler | OnePlus' scheduler modules didn't handle 6.18's delayed dequeue of sleeping tasks | Ported (test-64); HMBird II upgraded to OnePlus 16's official native 6.18 `oplus_bsp_sched_ext` |
| Freezer (ColorOS 17) | Older 6.6/6.12 `oplus_sys_hans` lacked ColorOS 17 `ofreezer` `persistent` protocol & `g_skip_trans_binder_reply` | Upgraded to OnePlus 16's official native 6.18 `oplus_sys_hans` (`vendor_ext/oplus_sys_hans/`) |
| Memory | OnePlus' own zsmalloc copy predates the 6.17 rework | Replaced with `memcomp` (`CONFIG_MEMCOMP=y`, zstd) on the kernel's `zsmalloc` (or hybridswap when `OP13_MEMCOMP=0`) |
| Memory (ColorOS 17) | OnePlus' UX memory pool (`uxmem_opt`) handed slab pages that still held a reference, and its allocation hook stopped UX threads' large allocations from falling back to vmalloc | Pool pages handed out frozen; the hook leaves the allocation flags alone, as the OnePlus 15's version does (test-70) |
| Mobile data | 6.18.65 flushes the IOMMU's TLB only when an unmap reports its range; Qualcomm's SMMU driver never did, so stale translations stayed | The SMMU driver reports each unmapped range, so every unmap is flushed again (test-75) |
| Cellular drop (~24h) | OnePlus 13's obfuscated `rmnet_shs` failed to build on 6.18 (`softnet_data->dropped` removed), falling back to OnePlus 15's `rmnet_shs.ko` and leaking QMI WDS clients | Patched OP13's `rmnet_shs_main.c` (`numa_drop_add`) and `rmnet_perf_tcp.c` in `scripts/oplus_fix.py` so both build natively from `op13` |
| Boot image | `boot-full` was larger than the 96 MB `boot` partition: it ran with `fastboot boot` but couldn't be flashed | The driver layer is zstd-compressed (~67 MB `Image` / < 96 MB `boot-full.img`), and GKI's own kernel command line is kept |
| GPU frequency | The SoC's own copies of the GPU governors registered `msm-adreno-tz` before the GPU driver, whose built-in one then failed | The SoC's copies left out; the GPU driver's governor scales the GPU (test-71) |
| Add-on `cvchg.ko` | Disabling `SLUB_DEBUG` & `MEM_ALLOC_PROFILING` changes `module_layout` CRC so prebuilt `cvchg.ko` fails to load | Native `cvchg.ko` is compiled directly against `out/gki` (both locally and in GitHub Actions) |

## Building

Builds run in [GitHub Actions](https://github.com/JlANBA/op13_kernel_6.18/actions), started by hand (`gh workflow run build.yml --ref main`); about 35 minutes with a warm cache. The workflow builds with `OP13_PERF=1 OP13_MEMCOMP=1`, fetches open-source `op13-cvchg` and `op13-battery-unlock` (`uvctl`), compiles a matched native `cvchg.ko`, and packages the Clean/KSU-LKM AnyKernel3 zips and Open-Source Add-on zip.

To build locally on an x86_64 or arm64 Linux host with LLVM 22:

```bash
export OP13_PERF=1 OP13_MEMCOMP=1
bash scripts/fetch.sh         # all sources at pinned revisions
bash scripts/get_clang.sh     # optional on x86_64: Google's clang instead of the system's
bash scripts/build_gki.sh     # kernel (ACK 6.18.70 + BORE 7.0.6 + memcomp + Rust Binder + NoMount)
bash scripts/build_soc.sh     # SoC drivers
bash scripts/build_tp.sh      # Qualcomm techpacks
bash scripts/build_oplus.sh   # OnePlus boot drivers
bash scripts/build_extra.sh   # touch drivers
bash scripts/build_vendor.sh  # OnePlus drivers, WALT, OnePlus 16 HMBird II & HANS
bash scripts/build_display.sh # the OnePlus 13's display driver
bash scripts/build_bootimg.sh # boot images (ZSTD initramfs, < 96 MB)
bash scripts/build_ksu_lkm.sh # matched official KernelSU LKM (android17-6.18_kernelsu.ko)
bash scripts/build_ak3.sh     # Clean & KSU-LKM AnyKernel3 zips
```

Each CI run produces three boot images in its artifacts alongside the AnyKernel3 and Add-on zips:

| Image | Contents |
|:--|:--|
| `boot-full.img` | The full kernel with every driver |
| `boot.img` | The same, but drivers new to the port (audio, camera, Wi-Fi, charger and others) aren't loaded; stops at the boot animation |
| `diag-nolayer.img` | The bare kernel without the rebuilt drivers; reaches first-stage init, then restarts after about 15 seconds |

## Tools

- [`tools/heat.sh`](tools/heat.sh) — shows what keeps the phone busy or warm (CPU and GPU load, temperatures, wakeups); run it as root on the phone. Usage is in the script's header.
- [`tools/remote_payload.py`](tools/remote_payload.py) — extracts single partitions from an OTA zip over HTTP without downloading the whole package.

## Credits

- **[JiaqiLi404/android_kernel_618_for_sm8550](https://github.com/JiaqiLi404/android_kernel_618_for_sm8550)** — the Xiaomi 13 Pro (SM8550) 6.18 port this project is based on: its SoC adaptation, driver build approach, kernel changes and boot-image method.
- **[palazik/op13_kernel_6.18](https://github.com/palazik/op13_kernel_6.18)** & **[palazik/android_kernel_common_oneplus_sm8750](https://github.com/palazik/android_kernel_common_oneplus_sm8750)** — upstream OnePlus 13 6.18 port and base 6.6 reference.
- **[OnePlusOSS](https://github.com/OnePlusOSS)** — [android_kernel_oneplus_sm8850](https://github.com/OnePlusOSS/android_kernel_oneplus_sm8850), [android_kernel_modules_and_devicetree_oneplus_sm8850](https://github.com/OnePlusOSS/android_kernel_modules_and_devicetree_oneplus_sm8850), [android_kernel_modules_and_devicetree_oneplus_sm8750](https://github.com/OnePlusOSS/android_kernel_modules_and_devicetree_oneplus_sm8750), and [android_kernel_modules_and_devicetree_oneplus_sm8975](https://github.com/OnePlusOSS/android_kernel_modules_and_devicetree_oneplus_sm8975) (OnePlus 16 native 6.18 `sched_ext` & `hans`).
- **[LineageOS/android_kernel_oneplus_sm8650-modules](https://github.com/LineageOS/android_kernel_oneplus_sm8650-modules)** — OnePlus' display extension for the OnePlus 12, used as a reference for the brightness interface.
- **[tiann/KernelSU](https://github.com/tiann/KernelSU)** — official out-of-tree KernelSU LKM (`android17-6.18_kernelsu.ko`).
- **[maxsteeel/nomount](https://github.com/maxsteeel/nomount)** — built-in zero-mount VFS redirection (`v2.4.1`, `CONFIG_NOMOUNT=y`).
- **[aerath-stuff/fgetpriority](https://github.com/aerath-stuff/fgetpriority)** — fast ARM64 `getpriority` branch-patch optimization (`a019fca`).
- **[walunt236/op13_kernel_6.18](https://github.com/walunt236/op13_kernel_6.18)** — 6.18 performance tuning (`memcomp`, Pure Rust Binder + Oplus HANS vendor hooks bridge, Sync VIP queue, Oryon Rust `-Copt-level=3`, Clang Full LTO + AutoFDO, M24 single-SoC stripping & ARM64 `HAVE_STATIC_CALL` / LRCPC `ldapr`, SM8750 GMU HFI `host_based_dcvs` guards, live GPU ARC UV `chaos_gpu_uv`, wakeup coalescer, SLUB sheaves, `sched_ext` newidle balance fix, Oryon BBML2, `binder_debug`, `oplus_btuart_ux` fix, and MM/FS/ARM64 backports).
- **[UserCrazyLove/op13_kernel_6.18](https://github.com/UserCrazyLove/op13_kernel_6.18)** & **[UserCrazyLove/op13_kernel_7.3](https://github.com/UserCrazyLove/op13_kernel_7.3)** — OnePlus 13 downstream reference (`bushi.love` patchset packaging for Rust Binder HANS bridge, ACK-rebased BORE, and Linux 7.3.11 bring-up foundation).
- **[firelzrd/bore-scheduler](https://github.com/firelzrd/bore-scheduler)**, **[firelzrd/adios](https://github.com/firelzrd/adios)** & **[CachyOS/kernel-patches](https://github.com/CachyOS/kernel-patches)** — BORE (`7.1.0r2`, Burst-Oriented Response Enhancer) CPU scheduler (`CONFIG_SCHED_BORE`) and ADIOS (`4.0.0-rc1`) I/O scheduler.
- **[nakixii/memcomp](https://github.com/nakixii/memcomp)** — in-memory compressed page backend (`CONFIG_MEMCOMP`).
- **[aapplle/op13-cvchg](https://github.com/aapplle/op13-cvchg)** — open-source GPL-2.0 multi-protocol constant-voltage & thermal charging controller (`cvchg v2.5.0` / `cvchg.ko`) integrated into the 6.18/7.3 Kernel Add-on Module.
- **[aapplle/op13-battery-unlock](https://github.com/aapplle/op13-battery-unlock)** — open-source GPL-2.0 silicon-carbon battery shutdown-voltage & DDRC unlock controller (`uvctl v13.0.0` / `uvctl.ko`) and ColorOS COUI WebUI styling reference.
- **[luckyzyx/LuckyTool](https://github.com/luckyzyx/LuckyTool)** — ColorOS 16/17 Luminous Liquid Glass floating dock, button, and dialog interaction design inspiration for the `v4.0` WebUI.
- **[ItosEO/COUI-Kit](https://github.com/ItosEO/COUI-Kit)** — ColorOS COUI day/night semantic color palette reference for the Add-on WebUI.
- **Qualcomm** — the SoC and techpack drivers.
- **Google** — [Android Common Kernel](https://android.googlesource.com/kernel/common), [clang](https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86) and [mkbootimg](https://android.googlesource.com/platform/system/tools/mkbootimg).
- **[JlANBA/op13_kernel_6.18](https://github.com/JlANBA/op13_kernel_6.18)** & **[JlANBA/op13_hmbird_II_6.18](https://github.com/JlANBA/op13_hmbird_II_6.18)** — flashable ZSTD driver layer, GKI command line preservation, and standalone OnePlus 16 native 6.18 HMBird II packaging.

## License

GPL-2.0, like the kernel sources it builds. See [LICENSE](LICENSE).
