# bushi.love · OnePlus 13 Linux 7.3.11

[![检查](https://github.com/UserCrazyLove/op13_kernel_7.3/actions/workflows/check.yml/badge.svg?branch=main)](https://github.com/UserCrazyLove/op13_kernel_7.3/actions/workflows/check.yml)

由 [UserCrazyLove](https://github.com/UserCrazyLove) 维护的一加 13（SM8750 / PJZ110）个人下游 **Android Common Kernel 7.3.11** 内核构建仓库，独立剥离自 [op13_kernel_6.18](https://github.com/UserCrazyLove/op13_kernel_6.18)。

## 核心特性（`7.3.11-bushi.love`）

- **内核基线**：Android Common Kernel `7.3.11`（`CONFIG_LOCALVERSION="-bushi.love"`），使用 LLVM 22 / LLD + Rust 1.98.1 构建。
- **内存压缩（memcomp）**：移植自 6.18 EXP3，启用 `CONFIG_MEMCOMP=y`（默认 `zstd`，含冷页重压缩、字典压缩、去重、VMA 锁缺页处理及替代 `zram_opt` 的回收策略参数 `kswapd_swappiness=160`、`direct_swappiness=60`、`max_stored_pct=75`），启用内置 `CONFIG_ZSMALLOC=y`，关闭 `ZRAM` 与 `ZSWAP`；`memcomp_transport` 采用独立索引表以保持 `struct swap_info_struct` KMI 零变动。
- **Root 与挂载**：内置官方 KernelSU（`32776`）与 NoMount（协议 24，适配 Hybrid-Mount 6.3.0+）。
- **驱动与适配补丁**：
  - `scripts/ack-7311-op13-*.patch`：OP13 启动、KernelSU、NoMount、NVMEM 畸形 DT cell 容错（修复 `sdam@7000` 与 `qti-ocp-notifier`）以及 KMI 安全的 `memcomp` 移植补丁。
  - `scripts/soc-7311.patch`、`media-7311-drm.patch`、`vendor-7311.patch`、`audcam-7311.patch`：适配 7.3.11 API 的全量 408 个 SM8750/OPLUS 外部驱动（含 `qcom-spmi-sdam` `-ERANGE` 修复、`IRQF_ONESHOT` 清理、壳温三模块 `horae_shell_temp` / `oplus_ipa_thermal` / `thermal_pa_adc`、`oplus_mms_gauge` 日志治理等）。
- **电池伴生模块（可选）**：`bushi_power-v1.1.0-7.3.11-bushi.love.zip`（整合恒压快充 `cvchg v2.4.2` 与电池解容 `uvctl v13.0.0`，首次安装解容默认关闭、升级保留原配置；另提供 `optional/` 独立模块包，与整合包二选一）。

## 交付产物

| 文件 | 说明 |
| --- | --- |
| `AnyKernel3-OP13-7.3.11-bushi.love.zip` | AK3 卡刷包（已内置完整生产 cmdline 与 ZSTD initramfs 驱动层，保留手机原 `boot` header 与 AVB footer） |
| `boot-full.img` | 96 MiB 完整 header v4 `boot` 分区镜像（含原厂匹配 AVB hash footer，支持 `fastboot boot` 或 `fastboot flash boot`） |
| `bushi_power-v1.1.0-7.3.11-bushi.love.zip` | 整合电池管理 KernelSU 模块（恒压快充 + 电池解容，已做 CMS 签名校验与 `qemu-aarch64` 离线测试） |
| `optional/cvchg-v2.4.2-7.3.11-bushi.love.zip` | 独立恒压快充模块（勿与 `bushi_power` 同装） |
| `optional/uvctl-v13.0.0-7.3.11-bushi.love.zip` | 独立电池解容模块（勿与 `bushi_power` 同装） |
| `SHA256SUMS` | 全部产物 SHA-256 校验表 |

## 本地构建

在已准备好 `src/common-test4-mc`、`out/gki-7311-release` 与 `port/{soc,media,vendor,audcam}` 的环境下，执行：

```bash
bash scripts/build_release_7311.sh
```

脚本会依次完成：
1. 构建并校验 `7.3.11-bushi.love` 内核与全部 GKI 模块（`verify_gki_7311.py`）。
2. 编译、签名并校验 408 个外部驱动（SoC 249 + Media 36 + Vendor 59 + Audcam 64）。
3. 打包 528 个模块驱动层（`vermagic=7.3.11-bushi.love`，29,275 个导入符号 0 CRC 差异），重链含 KernelSU + NoMount + 生产 cmdline 的最终 `Image`。
4. 生成并验证 `boot-full.img`（AVB）、`AnyKernel3-OP13-7.3.11-bushi.love.zip`（`test_ak3.sh`）以及 `bushi_power` 模块（`check_power_7311.py`）。

## 真机验证记录

- **设备与系统**：国行一加 13（`PJZ110`，24 GB RAM，SM8750），**ColorOS `PJZ110_17.0.1.202(CN01)`** 测试通过
- **验证项**：一次进入 Fastboot 并临时启动进入桌面（`BOOT_COMPLETED=1`、`CE=true`）、`TAINT=4096`（0 内核 `WARN_ON`/`BUG`/`Oops`）、`memcomp: using zstd` 激活、`/proc/swaps` 无 `zram0`、449 个在线模块、KernelSU `3.3.2` + NoMount 正常、5G SA + 充电 + 壳温区 + 振动/SDAM 全部 0 报错。

## 相关文档

- [TEST-7.3.11.md](TEST-7.3.11.md) / [TEST-BOOT-7.3.11.md](TEST-BOOT-7.3.11.md)
- [TEST-SOC-7.3.11.md](TEST-SOC-7.3.11.md) / [TEST-MEDIA-7.3.11.md](TEST-MEDIA-7.3.11.md) / [TEST-VENDOR-7.3.11.md](TEST-VENDOR-7.3.11.md) / [TEST-AUDCAM-7.3.11.md](TEST-AUDCAM-7.3.11.md)

## 来源与许可

感谢 [palazik](https://github.com/palazik/op13_kernel_6.18) 的一加 13 移植与构建框架、[JiaqiLi404](https://github.com/JiaqiLi404/android_kernel_618_for_sm8550) 的 SM8550 参考移植、[OnePlusOSS](https://github.com/OnePlusOSS) 和 [Android Common Kernel](https://android.googlesource.com/kernel/common) 提供的源码。

感谢 [JlANBA / Shaosu](https://github.com/JlANBA/op13_kernel_6.18) 的驱动适配与 AK3 相关工作，以及 [walunt236](https://github.com/walunt236/op13_kernel_6.18) 的性能优化与 Memcomp 补丁。

其他组件包括 [KernelSU](https://github.com/tiann/KernelSU)、[NoMount](https://github.com/maxsteeel/nomount)、[Hybrid-Mount](https://github.com/Hybrid-Mount/meta-hybrid_mount)、[AnyKernel3](https://github.com/osm0sis/AnyKernel3) 和 [aapplle](https://github.com/aapplle) 的可选恒压充电（[op13-cvchg](https://github.com/aapplle/op13-cvchg)）与电池解容模块（[op13-battery-unlock](https://github.com/aapplle/op13-battery-unlock)）。更多历史贡献见 [上游致谢](https://github.com/palazik/op13_kernel_6.18/blob/0866296accea2ccad3e0bd71e4a934b30d217932/README.md#credits)。

本项目遵循 [GPL-2.0](LICENSE)。第三方组件遵循各自的许可证，原始版权和补丁署名归相应作者所有。
