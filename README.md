# bushi.love · OnePlus 13 Linux 7.3.11

[![检查](https://github.com/UserCrazyLove/op13_kernel_7.3/actions/workflows/check.yml/badge.svg?branch=main)](https://github.com/UserCrazyLove/op13_kernel_7.3/actions/workflows/check.yml)

一加 13 国行版（PJZ110 / SM8750）的 Android Common Kernel 7.3.11 下游移植，由 [UserCrazyLove](https://github.com/UserCrazyLove) 维护。

[下载 r5-fix1 预发布版](https://github.com/UserCrazyLove/op13_kernel_7.3/releases/tag/v7.3.11-bushi.love-r5-fix1) · [查看 r4 正式版](https://github.com/UserCrazyLove/op13_kernel_7.3/releases/tag/v7.3.11-bushi.love-r4) · [构建说明](#构建入口与脚本索引)

## r5-fix1 适用范围

> **建议先临时启动。** 本版在国行一加 13（24 GB，ColorOS `PJZ110_17.0.2.300(CN01)`）上完成约 3 分 35 秒的开机检查，已核对运行内核、关键驱动及配套模块。尚未验证本版完整镜像刷入后的重启、长期稳定性、息屏续航或持续游戏表现。其他机型、地区和固件未验证。

本版提供两份启动镜像和一个 KernelSU 附加模块，**没有 AnyKernel3 刷机包**。r4、r5 和 r5-fix1 沿用 `7.3.11-bushi.love`，附加模块文件名也可能相同。请从同一发布页下载并核对 `SHA256SUMS`，不要跨版混用。

| r5-fix1 附件 | 用途 |
| --- | --- |
| `boot-fasttest.img` | 58.65 MiB，供 `fastboot boot` 临时启动，不要刷入分区 |
| `boot-full.img` | 96 MiB，完整 `boot` 镜像，带 AVB 测试密钥签名。仅供已备份并能恢复原厂镜像的用户进一步测试 |
| `bushi_addon-v1.0.0-7.3.11-bushi.love.zip` | 可选的 KernelSU 综合模块，含 WebUI、调度、内存、充电与电池设置。不能用作刷机包 |
| `SHA256SUMS` | 两份 IMG 和 ZIP 的 SHA-256 校验值 |

### 临时启动与回退

1. 确认机型、固件和已解锁的 Bootloader。备份数据及与当前系统匹配的原厂 `boot`，记录当前槽位并准备恢复方式。若只想试用内核，先不安装附加模块。
2. 在下载目录校验文件。只下载部分附件时可使用 `sha256sum -c --ignore-missing SHA256SUMS`，确认所需文件均显示 `OK`。
3. 手机进入 Bootloader Fastboot 模式后，在电脑执行以下命令。

   ```bash
   fastboot boot boot-fasttest.img
   ```

4. 进入系统后检查触控、网络、相机与充电。临时启动不写入 `boot` 分区，正常重启会重新使用原槽位的镜像。若另行安装了 KernelSU 模块，重启不会卸载它，返回其他内核前请先停用不匹配的模块。

### 附加模块与升级

- 安装前停用或卸载 `k618_kernel_tuning`、`bushi_power`、独立 `cvchg` 和 `uvctl`，并确保 KernelSU 已启用支持挂载的元模块，以便驱动守卫覆盖 `/vendor/bin/modprobe`。
- 从 KernelSU 安装同版 `bushi_addon`，重启时仍需引导匹配的内核。首次安装默认启用 `uvctl` A1，软件关机阈值为 **2800 mV**，升级保留已有设置。请了解低电量关机风险后再决定是否使用。温控放宽默认关闭。
- WebUI 提供系统接管、续航、均衡（默认）和性能四档 WALT。内存压缩默认 **LZ4**，可选 Zstd，修改后在下一次启动时生效。WebUI 不改写 `boot`，不在运行中切换压缩算法。

## 从 r4 升级有哪些变化

| 项目 | r5 / r5-fix1 的改动与实测 |
| --- | --- |
| 内存延迟与带宽 | 修正 SCMI 收发长度及高通协议版本声明。仅在监控器请求 CPUCP 时配置固件。本机 10 个监控器走内核采样，DDR 和 LLCC 投票随负载变化，未再出现原先的 `-34`、`-95` 或协议版本警告。固件拒绝时的回退分支未触发 |
| 调度与 Binder | 接入 ColorOS 17 的异步 Rust Binder UX 继承和超时撤销。实测 `async_ux_enable=1`，双簇 WALT 生效，HANS 已加载。将 `input_boost_freq` 注册权限调整为 `0664` |
| 启动与休眠 | 恢复高通 UART 驱动，互联和时钟优先由驱动自然同步。实测 7 个电源轨、5 个互联和 1 个时钟控制器全部同步。WebUI 分开显示启动同步、系统挂起和 AOSD/CXSD 硬件记录 |
| 温度与内存 | 修正温度单位，过滤无效传感器值，详细视图按需读取实时 HAL 机身温度。后台暂停刷新。实测 `memcomp` 使用 LZ4，PTShare 自动共享 125 个 VMA |
| 模块诊断 | 识别已注册的同名内置模块，批加载助手接收真实错误。保留原厂调用方的启动容错，增加 [离线日志分析工具](scripts/report_modload_7311.py) |

### 验证结果与已知问题

**构建校验。** 两份 Android v4 启动镜像包含相同的内核，完整镜像通过 AVB 校验。537 个内嵌模块的 30,486 项版本化符号引用全部匹配。537 个内嵌模块及两个附加驱动的签名、架构与版本检查均通过。

**真机观察。** SELinux 保持 Enforcing，KernelSU 32776 可用，`cvchg` 探针就绪，`uvctl` A1 生效。短时检查未见内核崩溃、Oops、卡死、OOM 或 GPU GMU 故障。以下情况仍需留意。

- **模块加载**。批次共 349 项，347 项成功，`f_fs_ipc_log.ko`（`-2`）和 `ptp_kvm.ko`（`-95`）被拒绝。另有 385 条 `module_layout` 冲突日志，涉及 218 个名称，无法据此推算缺失驱动数。构建校验只覆盖随包提供的模块。
- **休眠与功耗**。USB 连接期间系统挂起成功和失败次数均为 0，AOSD、CXSD 均无累计记录。13/13 同步仅说明启动依赖已就绪。整夜待机、持续游戏、内存压力和大功率快充均待验证。
- **ColorOS 兼容性**。URCC 启动脚本仍报告 chmod 失败，部分性能权限受 SELinux 限制。两个 QTI 辅助脚本仍有执行上下文错误。开机解锁前观察到一次通讯录日志线程访问加密存储的异常，尚未确认与内核有关。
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

以下是仓库的全量构建流程，包含可单独生成的 AK3。本次预发布仅交付上表列出的文件。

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
