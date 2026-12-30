# bushi.love · OnePlus 13 Linux 7.3.11

[![检查](https://github.com/UserCrazyLove/op13_kernel_7.3/actions/workflows/check.yml/badge.svg?branch=main)](https://github.com/UserCrazyLove/op13_kernel_7.3/actions/workflows/check.yml)

一加 13 国行版（PJZ110 / SM8750）的 Android Common Kernel 7.3.11 下游移植，由 [UserCrazyLove](https://github.com/UserCrazyLove) 维护。

[下载 r5-fix3 正式版](https://github.com/UserCrazyLove/op13_kernel_7.3/releases/tag/v7.3.11-bushi.love-r5-fix3) · [历史版本 r5-fix2](https://github.com/UserCrazyLove/op13_kernel_7.3/releases/tag/v7.3.11-bushi.love-r5-fix2) · [历史版本 r4](https://github.com/UserCrazyLove/op13_kernel_7.3/releases/tag/v7.3.11-bushi.love-r4) · [构建说明](#构建入口与脚本索引)

## r5-fix3 适用范围

> **仅在国行一加 13（PJZ110，24 GB，ColorOS `PJZ110_17.0.2.300(CN01)`）上验证。** 已完成 `boot-full.img` 刷入后的 **15 小时 40 分钟连续日用与整夜待机实测**（0 崩溃/Oops/OOM/GPU/F2FS 异常，真硬件深睡 AOSD 6h 03m / CXSD 7h 16m / DDR 7h 17m，Deep Doze 8h 01m 耗电约 0.38%/h），并已完成新版 `bushi_addon` 刷入重启验证（WALT 11/11 生效、`horae` 自动恢复、无 `service.sh` 残留父进程）。持续高负载游戏与大功率满充仍待更多样本验证。

请先临时启动，确认当前固件适配后再考虑刷入。本版同时提供 **AnyKernel3 刷机包**、两份启动镜像与配套 KernelSU 附加模块。从 r4 到 r5-fix3 沿用相同的内核版本字符串 `7.3.11-bushi.love`，附件文件名也可能相同。请从同一发布页下载并核对 `SHA256SUMS`，不要跨版混用。

| r5-fix3 附件 | 用途 |
| --- | --- |
| `AnyKernel3-OP13-7.3.11-bushi.love.zip` | 38.22 MiB，AnyKernel3 内核刷机包（含与 `boot-full.img` 逐字节一致的内核 `Image`）。可在支持 AK3 的工具或 Recovery 中刷入当前槽位，保留原有 boot 头与 AVB 属性并自动清理旧 `initcall_blacklist=qcom_geni_serial_init` |
| `boot-fasttest.img` | 58.65 MiB，供 `fastboot boot` 临时启动，不要刷入分区 |
| `boot-full.img` | 96 MiB，完整 `boot` 镜像，带 AVB 测试密钥签名。用于写入当前槽位的 `boot` 分区，刷前务必备份 |
| `bushi_addon-v1.0.0-7.3.11-bushi.love.zip` | 可选的 KernelSU 综合模块，含 WebUI、调度、内存、充电与电池设置。不能用作内核刷机包 |
| `SHA256SUMS` | 以上 4 个附件的 SHA-256 校验值 |

### 临时启动、正式刷入与回退

1. 确认机型、固件和已解锁的 Bootloader。备份数据及与当前系统匹配的原厂 `boot`，记录当前槽位并准备恢复方式。若只想试用内核，先不安装附加模块。
2. 在下载目录校验文件。只下载部分附件时可使用 `sha256sum -c --ignore-missing SHA256SUMS`，确认所需文件均显示 `OK`。
3. 手机进入 Bootloader Fastboot 模式后，在电脑执行以下命令临时启动：

   ```bash
   fastboot boot boot-fasttest.img
   ```

4. 进入系统后检查触控、网络、相机与充电。临时启动不写入 `boot` 分区，正常重启会重新使用原槽位的镜像。若另行安装了 KernelSU 模块，重启不会卸载它，返回其他内核前请先停用不匹配的模块。

5. 需要保留内核时，二选一：
   - **方式 A（AnyKernel3 刷入）**：在支持 AK3 的刷机工具/Recovery 中直接刷入 `AnyKernel3-OP13-7.3.11-bushi.love.zip`（首次从非 6.18/7.3 内核刷入时会自动将原厂 boot 备份到 `/sdcard/Download/boot-stock<slot>.img`）。
   - **方式 B（Fastboot 完整镜像）**：重新进入 Bootloader Fastboot，执行 `fastboot getvar current-slot` 核对槽位。确认已备份、设备匹配且临时启动正常后，执行 `fastboot flash boot boot-full.img`，写入成功后执行 `fastboot reboot`。这会覆盖当前槽位的整个 `boot`。请勿同时刷两槽，勿写入 `init_boot`、`vendor_boot` 或 `dtbo`，勿用测试签名镜像重新锁定 Bootloader。
6. 如需回退，先停用不兼容的附加模块，回到 Bootloader Fastboot，确认槽位与备份对应，再把该固件的原厂 `boot` 镜像刷回原槽位。若旧刷机包更改过其他分区，单独恢复 `boot` 无法撤销那些改动。

### 附加模块与升级

- 安装前停用或卸载 `k618_kernel_tuning`、`bushi_power`、独立 `cvchg` 和 `uvctl`，并确保 KernelSU 已启用支持挂载的元模块，以便驱动守卫覆盖 `/vendor/bin/modprobe`。
- 从 KernelSU 安装同版 `bushi_addon`，重启时仍需引导匹配的内核。首次安装默认启用 `uvctl` A1，软件关机阈值为 **2800 mV**，升级保留已有设置。请了解低电量关机风险后再决定是否使用。温控放宽默认关闭。
- WebUI 提供系统接管、续航、均衡（默认）和性能四档 WALT（11 项稳态节点由模块维护，5 项由高通 Perf HAL 动态接管）。内存压缩默认 **LZ4**，可选 Zstd，修改后在下一次启动时生效。WebUI 不改写 `boot`，不在运行中切换压缩算法。

## r5-fix3 更新内容

- **补齐 AnyKernel3 刷机包**：打包 `AnyKernel3-OP13-7.3.11-bushi.love.zip`，内含与 `boot-full.img` / `boot-fasttest.img` 完全一致的最新 `7.3.11-bushi.love` 内核 `Image`，刷入时自动清理 boot 头中残留的 `initcall_blacklist=qcom_geni_serial_init`。
- **WALT 日常调度（11/11 稳态生效）**：分离高通 Perf HAL（`vendor.qti.hardware.perf2`）每次滑动/启动动态覆写的 5 个节点（`policy0/6` `pl`、`policy0` `hispeed_load`/`up_rate_limit_us`、`top-app/cpu.uclamp.min`），仅对 11 个稳态节点执行写入、追踪与一致性判定，避免状态长期显示“部分生效 (11/16)”，同时保留全部 16 项实时读数并在 WebUI 标注 `perf_hal_managed` 节点数；补齐延迟生效成功日志。
- **`horae` 温控守护同步与自愈**：`bushi_ctl.sh` 在开关 `horae` 与重置温控时同步维护 `persist.sys.horae.enable`；未启用温控放宽时自动恢复旧模块残留的 `persist.sys.horae.enable=0` 并拉起 `horae`，解决 `shell_front`/`shell_frame`/`shell_back` 读数为 0 与 `HoraeHelper` 刷屏。
- **消除常驻 `service.sh` 父进程**：`common.sh` 新增 `boot_companion_exec` 并在 `service.sh` 后台启动 `cvchg`/`uvctl` 时以 `exec` 直接替换子 Shell，不再残留常驻的 `busybox sh service.sh`。
- **WebUI 修复**：解容页实时关机电压改读 `u.battery.effective_shutdown_mv` 并修正空值占位；调优页保存保留显式 `0` 值并对齐内存分档默认回退；充电功率曲线采样提示由 `10s` 对齐为实际的 `15s`。

## r5-fix2 修复内容

- **Memcomp** 修正去重候选最后一个引用释放时的字节统计，分别记录去重命中与二次压缩。单页处理期间沿用同一次读取的开关值，二者均关闭后停止周期性调度。
- **Binder UX** 异步事务接收端遇到旧加速对象恰好超时释放时，解锁后最多重试一次。
- **WALT** 优先使用文件锁，改进失效锁回收与系统模式参数恢复，保留暂时无法恢复的节点。启动脚本记录调优失败。
- **充电与温控** 配置改为原子写入，补充温控应用失败回退与守护进程退出清理。概览、充电曲线和剩余时间估计共用电流单位换算。对以微安上报的驱动，在本次开机首次识别单位前，小电流仍可能误判。

## 从 r4 升级有哪些变化

| 项目 | r5 系列的改动与实测 |
| --- | --- |
| 内存延迟与带宽 | 修正 SCMI 收发长度及高通协议版本声明。仅在监控器请求 CPUCP 时配置固件。本机 10 个监控器走内核采样，DDR 和 LLCC 投票随负载变化，未再出现原先的 `-34`、`-95` 或协议版本警告。固件拒绝时的回退分支未触发 |
| 调度与 Binder | 接入 ColorOS 17 的异步 Rust Binder UX 继承和超时撤销。实测 `async_ux_enable=1`，双簇 WALT 生效，HANS 已加载。将 `input_boost_freq` 注册权限调整为 `0664` |
| 启动与休眠 | 恢复高通 UART 驱动，互联和时钟优先由驱动自然同步。实测 7 个电源轨、5 个互联和 1 个时钟控制器全部同步。WebUI 分开显示启动同步、系统挂起和 AOSD/CXSD 硬件记录 |
| 温度与内存 | 修正温度单位，过滤无效传感器值，详细视图按需读取实时 HAL 机身温度。后台暂停刷新。实测 `memcomp` 使用 LZ4，PTShare 自动共享 125 个 VMA |
| 模块诊断 | 识别已注册的同名内置模块，批加载助手接收真实错误。保留原厂调用方的启动容错，增加 [离线日志分析工具](scripts/report_modload_7311.py) |

### 验证结果与已知问题

**构建校验。** 两份 Android v4 启动镜像包含相同的内核，完整镜像通过 AVB 校验。537 个内嵌模块的 30,486 项版本化符号引用全部匹配。537 个内嵌模块及两个附加驱动的签名、架构与版本检查均通过。

**真机观察（含 15h 40m 整夜日用实测）。** SELinux 保持 Enforcing，KernelSU 可用，`cvchg` 与 `uvctl` A1 生效。完整刷入后连续日用 15 小时 40 分钟，未见内核崩溃、Oops、BUG、卡死、OOM、GPU GMU 故障或 F2FS 异常，`/sys/fs/pstore` 为空。息屏 9h 14m 期间唤醒占比 5.7%，Deep Doze 累计 8h 01m（单次最长 3h 14m），Deep Doze 耗电 182 mAh（约 22.7 mAh/h ≈ 0.38%/h），综合息屏耗电约 0.77%/h；`qcom_stats` 实测真硬件深睡 AOSD 6h 03m、CXSD 7h 16m、DDR 休眠 7h 17m；`memcomp (lz4)` 压缩比约 3.75×～4.26×。刷入 r5-fix3 新版附加模块重启后，WALT 11/11 稳态生效（`perf_hal_managed=5`），`horae` 自动恢复运行，无残留 `service.sh` 进程。以下情况仍需留意。

- **模块加载**。批次共 349 项，347 项成功，`f_fs_ipc_log.ko`（`-2`）和 `ptp_kvm.ko`（`-95`）被拒绝。完整刷入后另有 392 条 `module_layout` 冲突日志，涉及 218 个名称，无法据此推算缺失驱动数。构建校验只覆盖随包提供的模块。
- **待机与挂起日志**。13/13 启动依赖同步与整夜真硬件深睡已实测通过；蜂窝在线待机时 `suspend_stats` 存在常规基带唤醒导致的短暂冻结中止（~0.03s），不影响 Deep Doze 续航。持续重度游戏和大功率满充表现仍待更多长期样本。
- **ColorOS 兼容性**。URCC 启动脚本仍报告 chmod 失败，部分性能权限受 SELinux 限制。两个 QTI 辅助脚本仍有执行上下文错误。若此前装过旧模块导致 `persist.sys.horae.enable=0`，新版模块会在首次开机时自动修复，再重启一次即可消除早期进程缓存的 `HoraeHelper` 日志。
- **存储**。完整刷入后，启动日志中仍有 `qmcs`、`spunvm` 非正常卸载提示和 F2FS 检查、checkpoint 重试记录，随后 `/data` 成功读写挂载。请保留数据备份。
- **调度功能**。HMBird II 已包含开源内核驱动，不分发专有用户态插件。实测 `sched_ext/state=disabled`。HANS 通过 Rust Binder 事务 ID 与 UID 跟踪同步调用，后台保活和冻结唤醒仍需长期观察。

## 内核基线

- 基于 `android18-7.3-lts` 与 Linux `v7.3.11`，使用 LLVM 22.1.2、Rust 1.98.1，内置 KernelSU、NoMount，保留 Rust Binder、Rust Ashmem、MGLRU、PTShare 和模块版本检查。
- 使用 PREEMPT、EEVDF + BORE，包含 8 个调度模块与 HANS。AutoFDO 沿用已有 OP13 样本，暂未对 7.3 单独采样。LTO、CFI、SCS 关闭，启动参数保留 `sched_proxy_exec=0`，默认 TCP 拥塞控制为 `cubic`。
- 早期移植细节和 AK3 刷入记录见 [r4 文档](https://github.com/UserCrazyLove/op13_kernel_7.3/blob/v7.3.11-bushi.love-r4/README.md)。这些记录只适用于对应构建。

## 核心补丁索引

- **GKI 核心补丁（`scripts/ack-7311-*.patch`）**
  - `ack-7311-merge.patch` / `ack-7311-icc.patch`：ACK 7.3 与 Linux `v7.3.11` 合并冲突消解及上游 `interconnect` debugfs 修复。
  - `ack-7311-op13-boot.patch` / `ack-7311-op13-nvmem.patch` / `ack-7311-op13-ucsi.patch`：OP13 启动适配、NVMEM 畸形 DT cell 容错与 UCSI 快充握手修复。
  - `ack-7311-op13-memcomp.patch` / `ack-7311-op13-memcomp-fix.patch` / `ack-7311-op13-memcomp-select.patch` / `ack-7311-op13-ksu.patch` / `ack-7311-op13-nomount.patch`：KMI 安全 `memcomp`（含 dedup/recomp 修复）、KernelSU 与 NoMount 接入。
  - `ack-7311-op13-bore.patch` / `ack-7311-op13-bbr3.patch` / `ack-7311-op13-rust-binder.patch` / `ack-7311-op13-f2fs-ptshare.patch` / `ack-7311-op13-mm-arm64-backports.patch` / `ack-7311-op13-fs-gpio-fixes.patch` / `ack-7311-op13-modload-order.patch`：BORE、BBRv3、Rust Binder 分配器、F2FS、MM/ARM64、FS/GPIO 与二阶段模块校验修复。
  - `ack-7311-op13-autofdo.patch` / `ack-7311-op13-ptshare.patch` / `ack-7311-op13-hans.patch` / `ack-7311-op13-sched.patch`：r4 新增 AutoFDO、PTShare（含 `vms_complete_munmap_vmas` 修复与 arm64 全 ASID TLBI）、HANS 与 7.3 调度栈核心钩子。
- **SM8750 / OPLUS 树外驱动补丁**
  - `soc-7311.patch`、`media-7311.patch`、`media-7311-drm.patch`、`media-7311-r3.patch`（含 `hw_fence_soccp_listener` `wait_event_idle` 修复）、`vendor-7311.patch`、`audcam-7311.patch`、`sched-7311.patch`（8 个调度模块 7.3 适配）。

---

## 构建入口与脚本索引

以下是仓库的全量构建流程，产出与 r5-fix3 上表一致的 4 份交付文件。

按 `configs/sources.lock` 准备全部锁定源码（`mods8750`、`msm8750`、`hmbird` 可通过 `SCHED_SRC` 指向已有缓存目录）。

1. **准备 7.3.11 GKI 源码**
   ```bash
   bash scripts/prepare_gki_7311.sh          # 合并 ACK 7.3 + Linux v7.3.11 -> src/common
   bash scripts/prepare_op13_gki_7311.sh     # 按序应用全部 OP13 补丁 -> src/common-test4-mc
   ```
2. **全量构建与打包**（在准备好 `src/common-test4-mc`、`out/gki-7311-release` 与 `port/{soc,media,vendor,audcam}` 后）
   ```bash
   bash scripts/build_release_7311.sh
   ```
   完整脚本按以下顺序执行。
   - 构建并校验 `7.3.11-bushi.love` 内核与 GKI 模块（`verify_gki_7311.py`）。
   - 分阶段编译、签名并校验 408 个外部驱动，依次运行 `test_soc_7311.sh` → `test_media_7311.sh` → `test_vendor_7311.sh` → `test_audcam_7311.sh`。
   - 调用 `build_sched_7311.sh` 与 `build_hans_7311.sh` 编译并校验 8 个调度模块与 `oplus_sys_hans.ko`。
   - 生成加载清单并执行 `check_op13_load_7311.py`、GPU/HW Fence 顺序校验、`k618_stage_crc.py --strict`（537 模块全量 CRC 校验）与最终重链配置核对。
   - 生成并验证 `boot-fasttest.img`、`boot-full.img`（AVB）、`AnyKernel3-OP13-7.3.11-bushi.love.zip`（`build_ak3_7311.sh` + `test_ak3.sh`）以及唯一综合附加模块 `bushi_addon-v1.0.0-7.3.11-bushi.love.zip`（`build_cvchg.sh` + `build_uvctl.sh` + `build_addon_7311.py` + `check_addon_7311.py`）。
3. **语法与补丁自检**
   ```bash
   bash scripts/check_sources.sh
   ```

---

## 相关文档

- [TEST-7.3.11.md](TEST-7.3.11.md) / [TEST-BOOT-7.3.11.md](TEST-BOOT-7.3.11.md)
- [TEST-SOC-7.3.11.md](TEST-SOC-7.3.11.md) / [TEST-MEDIA-7.3.11.md](TEST-MEDIA-7.3.11.md) / [TEST-VENDOR-7.3.11.md](TEST-VENDOR-7.3.11.md) / [TEST-AUDCAM-7.3.11.md](TEST-AUDCAM-7.3.11.md)

## 来源与许可

感谢 [palazik](https://github.com/palazik/op13_kernel_6.18) 的一加 13 移植与构建框架、[JiaqiLi404](https://github.com/JiaqiLi404/android_kernel_618_for_sm8550) 的 SM8550 参考移植、[OnePlusOSS](https://github.com/OnePlusOSS) 和 [Android Common Kernel](https://android.googlesource.com/kernel/common) 提供的源码。

感谢 [JlANBA / Shaosu](https://github.com/JlANBA/op13_kernel_6.18) 的驱动适配、HMBird II 驱动移植与 AK3/控制台相关工作，以及 [walunt236](https://github.com/walunt236/op13_kernel_6.18) 的性能优化与 Memcomp 补丁。

其他组件包括 [KernelSU](https://github.com/tiann/KernelSU)、[NoMount](https://github.com/maxsteeel/nomount)、[Hybrid-Mount](https://github.com/Hybrid-Mount/meta-hybrid_mount)、[AnyKernel3](https://github.com/osm0sis/AnyKernel3) 和 [aapplle](https://github.com/aapplle) 的恒压充电（[op13-cvchg](https://github.com/aapplle/op13-cvchg)）与电池解容模块（[op13-battery-unlock](https://github.com/aapplle/op13-battery-unlock)）。更多历史贡献见 [上游致谢](https://github.com/palazik/op13_kernel_6.18/blob/0866296accea2ccad3e0bd71e4a934b30d217932/README.md#credits)。

本项目遵循 [GPL-2.0](LICENSE)。第三方组件遵循各自的许可证，原始版权和补丁署名归相应作者所有。
