# OnePlus 13 (PJZ110 / SM8750) — ACK 7.3.11 First Real-Device Bring-Up (`7.3.11-bushi.love-test4`)

## Summary

`7.3.11-bushi.love-test4` is the first real-device ColorOS 17 bring-up package built on **Android 18 ACK Linux 7.3.11** (base commit `4c3141cfd9306837433413b7dcbcb2a95bbf8419`, isolated branch `test4-op13` with 21 ColorOS 17 boot/bring-up patches exported in `scripts/ack-7311-op13-boot.patch`).

No phone partitions are required from the user: all 529 modules (`/lib/modules/*`), load lists, and the freestanding ARM64 helper `/k618_umh` are embedded in `Image` via a ZSTD-compressed `initramfs_last` layer that unpacks **after** the bootloader's stock `vendor_boot` and `init_boot` ramdisks.

## Build & Verification Facts (100% Verified Locally)

- **GKI Kernel (`out/gki-7311-test4`)**:
  - Raw base `Image`: `67,142,144` bytes (`sha256: d66455f6f23b71d965178907d5f4eecc86633803d59c5e2e846b2e989d203d46`)
  - Relinked `Image.full` (with ZSTD `initramfs-full.cpio`): `67,142,144` bytes (`sha256: b3763e77d5cf5553aa20914ea0808485645a58808ca1972312707d2110335250`)
  - `vmlinux.symvers`: bit-for-bit identical before and after relink
  - Key configs: `CONFIG_ARM64_4K_PAGES=y`, `CONFIG_RUST=y`, `CONFIG_ANDROID_BINDER_IPC_RUST=y`, `CONFIG_ASHMEM_RUST=y`, `CONFIG_MEMCG_V1=y`, `CONFIG_STATIC_USERMODEHELPER=n`, `CONFIG_CMDLINE_EXTEND=y`, `CONFIG_PSTORE_RAM=y`, `CONFIG_RD_ZSTD=y`, `CONFIG_INITRAMFS_COMPRESSION_ZSTD=y`, `CONFIG_TMPFS_XATTR=y`, `CONFIG_TMPFS_POSIX_ACL=y`, `CONFIG_LOG_BUF_SHIFT=18`, `CONFIG_DRM_CLIENT=y`, `CONFIG_DRM_DISPLAY_HELPER=y`, `CONFIG_HWMON=n`, `CONFIG_CORESIGHT=m`, `CONFIG_PID_IN_CONTEXTIDR=y`
  - GKI modules: 147 signed ARM64 modules (`8,147` matching versioned imports, including `clk-scmi.ko`, `snd-soc-hdmi-codec.ko`, `tls.ko`, `ptp_kvm.ko`, `mtd*.ko`)
- **External Modules (`out/audcam-7311.jvzgpG` + `tango32.ko` + `k618_load.ko`)**:
  - 405 external modules rebuilt & signed against `test4` (`249` SoC + `36` Media/GPU/Display/Touch + `56` Vendor/Charging/Wi-Fi 7/IPA + `64` Audio/Camera/RMNET-ext): **23,316 matching versioned imports, 552 modules in acyclic depmod graph**
  - Ported `tango32.ko` (`current->futex.compat_robust_list` for Linux 7.3) and `k618_load.ko` + static ARM64 `/k618_umh` (888 B)
  - Final staged layer (`/lib/modules`): **529 signed modules** (403 external + 126 GKI; safety drops: `governor_msm_adreno_tz`, `governor_gpubw_mon`, `qcom-dload-mode`, `qcom_dynamic_ramoops`, `oplus_bsp_memleak_detect` + `mods-drop.txt`)
  - `k618_stage_crc.py`: **529 modules, 29,960 versioned imports checked, 0 differ, 0 with no provider here**
  - Load schedule (`mklists.py`): 108 first-stage modules (incl. `tango32.ko`, `oplus_mdmfeature.ko`, `msm_drm.ko`, `msm_kgsl.ko`, `smcinvoke_dlkm.ko`, `qseecom_dlkm.ko`, `dwc3-msm.ko`, `usb_f_gsi.ko`) + `k618_load.ko`; 347 batch modules (34 peripheral/charging extras loaded last with `async_probe=1`); 71 on-demand only; DFR watchdogs held back
- **Packaging & Verification**:
  - `boot-full.img`: raw 64 MiB (`67,149,824` B, 32 MiB below 96 MiB limit), padded with AVB hash footer to `100,663,296` B (`sha256: 7ef4e3a19709aa70c7f620dff8d7e4c9351a1447892c3507e2a4c4453e2d54cc`)
  - `AnyKernel3-OP13-7.3.11-bushi.love-test4.zip`: `42,462,464` bytes (`sha256: b3bb15db0e117076d54043b4320fd0f45a583db7c571a1680b9195071a668cf5`)
  - `test_ak3.sh` (via ARM64 `magiskboot` under `qemu-aarch64`): PASS on both synthetic stock 6.6 boot image (`2025-01-01`) and `boot-full.img` (`2026-12-01`) — kernel replaced, header & AVB footer preserved
  - QEMU `virt` full module run (`test4-qemu-virt.log`): **392/392 modules loaded**, `QRTR datagram OK`, `PJZ110 bitmap and DMA fence tests passed`, `GKI7311: PASS`, **0 `WARNING:` / `BUG:` / `Oops:` / `CFI failure`**
  - QEMU `Image.full` end-to-end smoke test (`qemu-image-full-smoke.log`): verified built-in ZSTD `initramfs_last` overwrites stale external initrd (`INITRAMFS_LAST_OK`), `/k618_umh /lib/modules/tango32.ko` loads `tango32` live with exit code 0 (`TANGO32_LOADED_OK`), and built-in `CONFIG_CMDLINE` + `CMDLINE_EXTEND` active

## Scope & Real-Hardware Status

- **Not yet tested on physical OnePlus 13 hardware.** All verification above is local static + QEMU + `test_ak3.sh`.
- **Bring-up logger (`OP13_LOGGER=1`) is enabled by default**:
  - `op13_ramoops=0x240000@0x880000000 ramoops.console_pin=98304 loglevel=7`
  - `op13_deadline=60` (if `zygote`/`system_server` is not up at 60 s, replays kernel errors + D-state tasks + CPU backtraces to pstore every 60 s)
  - `op13_hold_reboot=1` & `panic=0` (holds programmatic restarts so a forced **Power + VolUp** reset preserves the RAM pstore log instead of cold-rebooting into recovery and wiping RAM)
  - `op13_modload_tolerate=1` (logs any failing module load without aborting first-stage init)
- KernelSU / NoMount / WALT / HMBird II are intentionally excluded from `test4` to keep the first 7.3.11 real-device boot clean; they will be layered in `test5` once `test4` boots on hardware.

## Safe First-Boot Testing Procedure (OnePlus 13 PJZ110, Unlocked Bootloader)

1. **Recommended first test (non-destructive, does NOT flash `boot` partition)**:
   ```bash
   adb reboot bootloader
   fastboot boot boot-full.img
   ```
   A reboot immediately returns to your stock kernel.
2. **If it boots to launcher / ADB**:
   - Check `adb shell uname -a` (should report `7.3.11-bushi.love-test4`)
   - Collect `adb shell dmesg > dmesg-test4.txt` and `adb shell lsmod > lsmod-test4.txt`
3. **If it stays on the boot logo > 90 s (or holds a restart)**:
   - Hold **Power + Volume Up** until the phone resets back into your stock ColorOS kernel.
   - Once booted into stock ColorOS, collect the preserved pstore console log:
     ```bash
     adb shell su -c "ls -la /sys/fs/pstore && cat /sys/fs/pstore/console-ramoops-0" > pstore-test4.txt
     ```
   - Send `pstore-test4.txt` back so we can pinpoint the exact first failing line on real SM8750 hardware.
