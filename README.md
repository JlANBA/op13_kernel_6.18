# bushi.love · OnePlus 13 Linux 7.3.11

[![检查](https://github.com/UserCrazyLove/op13_kernel_7.3/actions/workflows/check.yml/badge.svg?branch=main)](https://github.com/UserCrazyLove/op13_kernel_7.3/actions/workflows/check.yml)

由 [UserCrazyLove](https://github.com/UserCrazyLove) 维护的一加 13（SM8750 / PJZ110）个人下游 **Android Common Kernel 7.3.11** 内核构建仓库，独立剥离自 [op13_kernel_6.18](https://github.com/UserCrazyLove/op13_kernel_6.18)。

## 核心特性（`7.3.11-bushi.love`）

- **内核基线**：Google `android18-7.3-lts`（ACK 7.3）三方合并 Linux 主线稳定版 `v7.3.11`（`CONFIG_LOCALVERSION="-bushi.love"`），使用 LLVM 22 / LLD + Rust 1.98.1 构建；原生保留 **Rust Binder**（`CONFIG_ANDROID_BINDER_IPC_RUST=y`）、**Rust Ashmem**（`CONFIG_ASHMEM_RUST=y`）、**io_uring**、**MGLRU**、**ARM64 PAC / BTI / MTE** 及完整 **KMI 模块版本校验**（`CONFIG_MODVERSIONS=y`）。
- **内存压缩（memcomp）**：移植自 6.18 EXP3，启用 `CONFIG_MEMCOMP=y`（默认 `zstd`，含冷页重压缩、字典压缩、去重、VMA 锁缺页处理及替代 `zram_opt` 的回收策略参数 `kswapd_swappiness=160`、`direct_swappiness=60`、`max_stored_pct=75`），启用内置 `CONFIG_ZSMALLOC=y`，关闭 `ZRAM` 与 `ZSWAP`；`memcomp_transport` 采用独立索引表以保持 `struct swap_info_struct` KMI 零变动。
- **Root 与挂载**：内置官方 KernelSU（`32776`）与 NoMount（协议 24，适配 Hybrid-Mount 6.3.0+）。
- **GKI 核心补丁（`scripts/ack-7311-*.patch`）**：
  - `ack-7311-merge.patch` / `ack-7311-icc.patch`：ACK 7.3 与 Linux `v7.3.11` 合并冲突消解及上游 `interconnect` debugfs 修复。
  - `ack-7311-op13-boot.patch`：OP13 启动适配（`clk_core_hold_state`、显示交接、`bootconfig` 兼容等）。
  - `ack-7311-op13-nvmem.patch`：NVMEM 畸形 DT cell 容错（修复 `sdam@7000` 与 `qti-ocp-notifier`）。
  - `ack-7311-op13-ucsi.patch`：修复 Linux 7.3.11 上游 `ucsi_partner_change()` 中 `UCSI_USB4_IMPLIES_USB` 条件写反导致的充电器错误唤醒 `dwc3-msm`（`USB_ROLE_DEVICE`）问题，恢复 **UFCS** 与 **SUPERVOOC** 的 D+/D- 快充握手与稳定充电。
  - `ack-7311-op13-memcomp.patch` / `ack-7311-op13-ksu.patch` / `ack-7311-op13-nomount.patch`：KMI 安全的 `memcomp`、KernelSU 与 NoMount 接入补丁。
- **SM8750 / OPLUS 外部驱动补丁（408 个树外模块原生重编）**：
  - `scripts/soc-7311.patch`、`media-7311.patch`、`media-7311-drm.patch`、`vendor-7311.patch`、`audcam-7311.patch`：适配 7.3.11 API 的全量 408 个 SM8750/OPLUS 驱动（含 `qcom-spmi-sdam` `-ERANGE` 修复、`IRQF_ONESHOT` 清理、壳温三模块 `horae_shell_temp` / `oplus_ipa_thermal` / `thermal_pa_adc`、`oplus_mms_gauge` 日志治理等）。
- **电池伴生模块（可选）**：`bushi_power-v1.1.0-7.3.11-bushi.love.zip`（整合恒压快充 `cvchg v2.4.2` 与电池解容 `uvctl v13.0.0`，首次安装解容默认关闭、升级保留原配置；另提供 `optional/` 独立模块包，与整合包二选一）。

## 已知取舍与限制（供后续开发者参考）

为了在 ColorOS 17 + 6.6 起源的高通/一加 528 个树外驱动上稳定启动与日常使用，当前配置相比 Google 官方认证 GKI 及 6.18 EXP3/EXP4 存在以下明确取舍：

| 项目 | 当前状态 | 说明 |
| --- | --- | --- |
| **LTO / AutoFDO** | `CONFIG_LTO_NONE=y` | 暂未启用 ThinLTO / Full LTO（及 AutoFDO），优先保证快速迭代与稳定排错，后续可按需开启。 |
| **CFI / Shadow Call Stack** | `CONFIG_CFI`、`CONFIG_SHADOW_CALL_STACK` 关闭 | 528 个高通/一加树外驱动源自 6.6，部分函数指针签名在 Clang 22 严格 CFI 下易触发间接调用崩溃。 |
| **KASAN / KFENCE** | 均关闭 | 与 6.18 EXP3 一致，用于降低日常内存占用与运行时开销。 |
| **Proxy Execution** | 编译开启，启动参数 `sched_proxy_exec=0` | 沿用 6.18 兼容参数，避免安卓/高通侧调度路径兼容风险。 |
| **调度器与性能优化** | 纯净 Linux 7.3 主线 EEVDF | 尚未移植 6.18 EXP3/EXP4 的 BORE、WALT、HMBird II、SLUB sheaves 等额外调度/性能补丁（仅移植了 `memcomp`）。 |
| **CoreSight / STM 追踪模块** | 8 个模块保持不自动加载 | 仅用于硬件调试追踪，不影响任何日常功能（详见 `scripts/hold_trace_7311.py` 与 `TEST-BOOT-7.3.11.md`）。 |
| **驱动加载架构** | initramfs 内置 528 模块层 + `k618_load` | 无需修改 `vendor_dlkm` 分区即可在原厂 ColorOS 17 上接管加载 7.3.11 原生编译模块。 |

## 构建入口与脚本索引

仓库已清理 6.18 时期残留的旧构建脚本，保留的脚本职责如下：

1. **准备 7.3.11 GKI 源码**：
   ```bash
   bash scripts/prepare_gki_7311.sh          # 合并 ACK 7.3 + Linux v7.3.11 -> src/common
   bash scripts/prepare_op13_gki_7311.sh     # 按序应用 OP13 补丁（含 ucsi/nvmem/memcomp/KSU/NoMount）-> src/common-test4-mc
   ```
2. **全量构建与打包**（在已准备好 `src/common-test4-mc`、`out/gki-7311-release` 与 `port/{soc,media,vendor,audcam}` 的环境下）：
   ```bash
   bash scripts/build_release_7311.sh
   ```
   依次执行：
   - 构建并校验 `7.3.11-bushi.love` 内核与 GKI 模块（`verify_gki_7311.py`）。
   - 分阶段编译、签名并校验 408 个外部驱动：`test_soc_7311.sh` → `test_media_7311.sh` → `test_vendor_7311.sh` → `test_audcam_7311.sh`。
   - 打包 528 个模块驱动层（`mklists.py`、`hold_trace_7311.py`、`k618_stage_crc.py`），重链含 KernelSU + NoMount + 生产 cmdline 的最终 `Image`。
   - 生成并验证 `boot-full.img`（AVB）、`AnyKernel3-OP13-7.3.11-bushi.love.zip`（`build_ak3_7311.sh` + `test_ak3.sh`）以及 `bushi_power` 模块（`build_cvchg.sh` / `build_uvctl.sh` / `build_power.py` / `check_power_7311.py`）。
3. **语法与补丁自检**：
   ```bash
   bash scripts/check_sources.sh
   ```

## 交付产物

| 文件 | 说明 |
| --- | --- |
| `AnyKernel3-OP13-7.3.11-bushi.love.zip` | AK3 卡刷包（已内置完整生产 cmdline 与 ZSTD initramfs 驱动层，保留手机原 `boot` header 与 AVB footer） |
| `boot-full.img` | 96 MiB 完整 header v4 `boot` 分区镜像（含原厂匹配 AVB hash footer，支持 `fastboot boot` 或 `fastboot flash boot`） |
| `bushi_power-v1.1.0-7.3.11-bushi.love.zip` | 整合电池管理 KernelSU 模块（恒压快充 + 电池解容，已做 CMS 签名校验与 `qemu-aarch64` 离线测试） |
| `optional/cvchg-v2.4.2-7.3.11-bushi.love.zip` | 独立恒压快充模块（勿与 `bushi_power` 同装） |
| `optional/uvctl-v13.0.0-7.3.11-bushi.love.zip` | 独立电池解容模块（勿与 `bushi_power` 同装） |
| `SHA256SUMS` | 全部产物 SHA-256 校验表 |

## 真机验证记录

- **设备与系统**：国行一加 13（`PJZ110`，24 GB RAM，SM8750），**ColorOS `PJZ110_17.0.1.202(CN01)`** 测试通过
- **验证项**：
  - 一次进入 Fastboot 并临时启动进入桌面（`BOOT_COMPLETED=1`、`CE=true`）、`TAINT=4096`（0 内核 `WARN_ON`/`BUG`/`Oops`）；
  - `memcomp: using zstd` 激活、`/proc/swaps` 无 `zram0`、449 个在线模块、KernelSU `3.3.2` + NoMount 正常；
  - 5G SA、壳温区、振动/SDAM 全部 0 报错；
  - 应用 `ack-7311-op13-ucsi.patch` 后，实测快充（SUPERVOOC / UFCS / PD-PPS）恢复正常。

## 相关文档

- [TEST-7.3.11.md](TEST-7.3.11.md) / [TEST-BOOT-7.3.11.md](TEST-BOOT-7.3.11.md)
- [TEST-SOC-7.3.11.md](TEST-SOC-7.3.11.md) / [TEST-MEDIA-7.3.11.md](TEST-MEDIA-7.3.11.md) / [TEST-VENDOR-7.3.11.md](TEST-VENDOR-7.3.11.md) / [TEST-AUDCAM-7.3.11.md](TEST-AUDCAM-7.3.11.md)

## 来源与许可

感谢 [palazik](https://github.com/palazik/op13_kernel_6.18) 的一加 13 移植与构建框架、[JiaqiLi404](https://github.com/JiaqiLi404/android_kernel_618_for_sm8550) 的 SM8550 参考移植、[OnePlusOSS](https://github.com/OnePlusOSS) 和 [Android Common Kernel](https://android.googlesource.com/kernel/common) 提供的源码。

感谢 [JlANBA / Shaosu](https://github.com/JlANBA/op13_kernel_6.18) 的驱动适配与 AK3 相关工作，以及 [walunt236](https://github.com/walunt236/op13_kernel_6.18) 的性能优化与 Memcomp 补丁。

其他组件包括 [KernelSU](https://github.com/tiann/KernelSU)、[NoMount](https://github.com/maxsteeel/nomount)、[Hybrid-Mount](https://github.com/Hybrid-Mount/meta-hybrid_mount)、[AnyKernel3](https://github.com/osm0sis/AnyKernel3) 和 [aapplle](https://github.com/aapplle) 的可选恒压充电（[op13-cvchg](https://github.com/aapplle/op13-cvchg)）与电池解容模块（[op13-battery-unlock](https://github.com/aapplle/op13-battery-unlock)）。更多历史贡献见 [上游致谢](https://github.com/palazik/op13_kernel_6.18/blob/0866296accea2ccad3e0bd71e4a934b30d217932/README.md#credits)。

本项目遵循 [GPL-2.0](LICENSE)。第三方组件遵循各自的许可证，原始版权和补丁署名归相应作者所有。
