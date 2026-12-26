# bushi.love · OnePlus 13 Linux 7.3.11

[![检查](https://github.com/UserCrazyLove/op13_kernel_7.3/actions/workflows/check.yml/badge.svg?branch=main)](https://github.com/UserCrazyLove/op13_kernel_7.3/actions/workflows/check.yml)

由 [UserCrazyLove](https://github.com/UserCrazyLove) 维护的一加 13（SM8750 / PJZ110）个人下游 **Android Common Kernel 7.3.11** 内核构建仓库，独立剥离自 [op13_kernel_6.18](https://github.com/UserCrazyLove/op13_kernel_6.18)。

## 当前状态总览（7.3.11 r4）

> **实机验证状态**：已在国行一加 13（`PJZ110`，24 GB RAM，SM8750，ColorOS 17）上完成 **AK3 实机刷入 `boot_b` + `bushi_addon` 完整安装重启验证**（以及前期 `fastboot boot` 11.5+ 分钟峰值 10,389 线程高负载/退进程验证）。实机确认 `SELinux=Enforcing`、PTShare 默认开启（121+ VMA）、8 个调度模块与 `walt` 调频、HANS（Rust Binder）、`cvchg.ko` 全 13 个 kprobe 锚点、`uvctl` Mode A1（`2800 mV` 零芯片写入）、13 个 `state_synced` 深度休眠投票释放、UFS 自动休眠、WLAN RPS、ART ISA 与 4 处原厂驱动守卫全部生效，0 `Oops/BUG/hung_task/WQ_PERCPU/HFI Error/GMU Fault`。r3 与 r4 共用版本字符串 `7.3.11-bushi.love`，请按发布标签与 `SHA256SUMS` 区分，**切勿跨构建混用驱动或附加模块**。

### 已实现并验证的功能

1. **内核基线与基础架构**
   - Google `android18-7.3-lts`（ACK 7.3）三方合并 Linux 主线稳定版 `v7.3.11`（`CONFIG_LOCALVERSION="-bushi.love"`），基于 LLVM 22.1.2 / LLD + Rust 1.98.1 构建。
   - 保留原生 **Rust Binder**（`CONFIG_ANDROID_BINDER_IPC_RUST=y`）、**Rust Ashmem**（`CONFIG_ASHMEM_RUST=y`）、**io_uring**、**MGLRU**、**ARM64 PAC / BTI / MTE**、完整 **KMI 模块版本校验**（`CONFIG_MODVERSIONS=y`）与 SELinux `Enforcing`。
   - 内置官方 **KernelSU（32776）** 与 **NoMount（协议 24，适配 Hybrid-Mount 6.3.0+）**。
   - 保持 `PREEMPT` 抢占模型、内置 `memcomp`（`zstd` + ZSMALLOC，关闭 `ZRAM`/`ZSWAP`）、关闭运行期未启用的 `SLUB_DEBUG` 与 `MEM_ALLOC_PROFILING` 热路径开销；**BBRv3** 编译为模块，默认 TCP 拥塞控制保持 `cubic`。
2. **厂商调度栈全量移植（r4 新增）**
   - 通过 `ack-7311-op13-sched.patch` 与 `sched-7311.patch` 移植 8 个调度模块：`oplus_bsp_sched_assist`、`oplus_bsp_frame_boost`、`oplus_bsp_task_overload`、`cpufreq_bouncing`、`sched-walt`、`sched-penalty`、`oplus_bsp_close_loop` 与 `oplus_bsp_sched_ext`（**HMBird II** 内核驱动，源自 OnePlus 16 原生 6.18 开源 `sched_ext` 驱动并适配 7.3），与 **EEVDF + BORE 7.0.6** 协同工作。
   - 适配 7.3 扁平 CFS 根队列（`exclude_ux_vruntime`/`avg_vruntime` 64 位除法与根队列读取）、`put_prev_task_fair`/`enqueue_hierarchy` 顺序与 7.3 任务级 CFS 限流（`android_rvh_enqueue_task_fair` / `android_rvh_dequeue_task_fair`）。
   - 修复 `inputboost_wq`（`sched-walt`）与 `cb_qos_wq`（`cpufreq_bouncing`）缺少 `WQ_PERCPU` 标志触发的 7.3 内核警告。
   - 真机实测 8 个模块全部加载，双簇均运行 `walt` 调频策略，0 条 `WALT-BUG` 与工作队列警告。
3. **PTShare 自动页表共享（r4 新增并修复致命崩溃）**
   - 新增 `ack-7311-op13-ptshare.patch`，启用 `CONFIG_PTSHARE=y`（关闭 `HUGETLB_PAGE`，保留 THP），默认 `vm.ptshare_auto=1`。
   - 修复 7.3 移植中 `mm/vma.c:vms_complete_munmap_vmas()` 误用 `current->mm` 导致的致命空指针崩溃（进程退出时 `current->mm == NULL` 触发写锁泄漏与整机卡死重启），恢复 `vms->vma->vm_mm` 与空指针保护；同时加固 `arch/arm64/include/asm/tlbflush.h` 的全 ASID TLB 刷新（`ptshare_flush_all_asids`）。
   - 真机默认开启 `ptshare_auto=1`，实测共享 VMA 达 123 个，经历高线程峰值（10,389）与大批量进程退出后保持稳定。
4. **ColorOS 17 HANS（r4 新增）**
   - 新增 `ack-7311-op13-hans.patch` 与 `modules/hans/`，编译打包 `oplus_sys_hans.ko`，对接 `ofreezer` 与 Rust Binder 事务/回复/异步余量通知；真机实测 `oplus_hans: ofreezer ready (Rust Binder)`。
5. **AutoFDO 编译优化（r4 新增）**
   - 新增 `ack-7311-op13-autofdo.patch`，启用 `CONFIG_AUTOFDO_CLANG=y`（沿用 LLVM 22 BTI 兼容处理，禁用机器函数拆分），初次 GKI 编链与最终重链共用 `perf/kernel.afdo`（树外模块不启用）。
6. **GPU / 硬件围栏 / 显示 / 快充驱动修复（延续 r3 并在 r4 补强）**
   - 保留 r3 全部修复：SYNX 与 `msm_hw_fence` 互操作完全恢复、Adreno 830v2 GMU `HFI Error 8 / Fault id:32` 清零、DRM bridge `devm_drm_bridge_alloc()` 迁移、UCSI 快充握手修复与二阶段模块重复 CRC 误报清零。
   - r4 在 `media-7311-r3.patch` 中将 `msm_hw_fence_so`（`hw_fence_soccp_listener`）的不可中断 `wait_event` 改为 `wait_event_idle`，真机确认该内核线程保持 `I`（Idle）状态，彻底消除每 61 秒 `hung_task` 误报与 +1.0 负载虚高。
7. **统一综合附加模块 `bushi_addon`（r4 新增，取代 `bushi_power` 与独立包）**
   - 从 6.18 移植并适配至 7.3（`tools/bushi_addon/`、`scripts/build_addon_7311.py`、`scripts/check_addon_7311.py`），作为唯一伴生 KernelSU 模块分发。
   - 整合 ColorOS 风格 WebUI 控制台、原厂驱动防覆盖守卫（`wlan_ko_guard.sh` / `data_record_guard.sh` / `/vendor/bin/modprobe`）、**PTShare 实时状态与开关**、`memcomp`/VM/WALT/深度休眠 13 设备 `state_synced` 投票释放、充电功率曲线与温控放宽、恒压快充（`cvchg v2.4.3`）与电池解容（`uvctl v13.0.0`，**首次安装默认开启 A1 2800 mV**，升级保留原配置）。
   - 已通过 CMS SHA256 签名校验、`qemu-aarch64` 真二进制离线安装/迁移/脏 B 模式/内核版本/冲突检测验证、WebUI JS 语法校验，以及真机 7.3 完整安装重启实测（`cvchg.ko` 全锚点就绪、`uvctl` A1 `2800 mV` 生效、13/13 `state_synced=1`、4 处驱动守卫挂载、`svooc_daemon` 充电记录启动）。
8. **完整打包与签名校验**
   - 最终镜像内置 **537 个签名模块**（原有 528 + 8 调度 + 1 HANS），**30,471 项版本化符号导入** 0 差异、0 缺失提供方，537/537 模块 CMS SHA256 签名与 `vermagic` 全部通过。
   - AK3、`boot-fasttest.img` 与 `boot-full.img` 内核 SHA-256 完全一致，内嵌 `IKCFG_ST` 与 `config-release` 一致，通过 `test_ak3.sh`（模拟原厂、6.18 EXP4、7.3 r3 三种刷入测试）与 `avbtool verify_image`。

---

### 尚未完成与已知限制（待后续推进）

以下项目**尚未完成或尚缺充分真机数据**，请刷入前知悉：

| 类别 | 当前状态与局限 | 后续计划 |
| --- | --- | --- |
| **长期稳定性与续航实测** | 已完成 AK3 实机刷入 + `bushi_addon` 安装重启及前期 11.5+ 分钟高负载/退进程验证，**尚未完成多日日用续航、深度休眠整夜耗电、30 分钟持续游戏温控、重度相机录像及长时间 PTShare/fork 压测** | 持续采集多日续航、Deep Sleep、帧率与温控数据 |
| **快充大功率实测** | `cvchg.ko` 全部 13 个 kprobe 锚点与 `uvctl` A1（`2800 mV`）已在真机 7.3 上加载生效，**尚未接入大功率 UFCS/SUPERVOOC/PPS 充电头做完整满血快充曲线与温控压测** | 接入原厂 UFCS/SVOOC 与第三方 PPS 充电头实测完整充电曲线 |
| **HMBird II 蜂鸟策略未启用** | 仅集成开源内核驱动 `oplus_bsp_sched_ext.ko`，不含 ColorOS 专有用户态插件 `libhmbirdm.so`；目前 `/sys/kernel/sched_ext/state` 为 `disabled` | 保持仅包含 GPL-2.0 内核侧驱动，不分发专有二进制 |
| **HANS × Rust Binder 语义差异** | Rust Binder 按事务 ID 与目标 UID 跟踪同步调用（上限 8,192 条，查询忽略超 30 分钟记录），无法完整还原原厂 C Binder 的线程栈与前台队列 | 需多日实测息屏推送、微信/QQ 后台保活与冻结核唤醒表现 |
| **AutoFDO 样本未针对 7.3 重采** | 当前使用从 6.18 沿用的 `perf/kernel.afdo`，尚无 7.3 专属 Profile 与对照跑分结论 | 待 7.3 长期稳定后在真机重新采集 7.3 Profile 对比收益 |
| **LTO / CFI / SCS** | `CONFIG_LTO_NONE=y`、`CONFIG_CFI` 与 `CONFIG_SHADOW_CALL_STACK` 均关闭（部分 6.6 树外厂商驱动函数指针在 Clang 22 严格 CFI 下易触发间接调用崩溃） | 后续分实验分支独立评估 ThinLTO 与逐步恢复 CFI/SCS |
| **Proxy Execution / 抢占模型 / TCP** | `Proxy Execution` 编译开启但启动参数保持 `sched_proxy_exec=0`；抢占模型保持 `PREEMPT`（未与 6.18 的 `PREEMPT_LAZY` 做同口径 AB 测试）；BBRv3 为模块、默认 `cubic` | 后续在同一基准下做功耗与帧时间对照测试 |
| **部分旧厂商锁钩子与非致命警告** | 如 `wake_boost` 因缺少旧版 `set_ttwu_callback` 自动跳过；部分厂商调度/驱动源码存在非致命 `-Wmissing-prototypes` 编译警告 | 按需清理并跟踪上游 7.3 演进 |
| **CoreSight / STM 追踪模块** | 8 个硬件追踪模块保持不自动加载（详见 `scripts/hold_trace_7311.py`） | 不影响日常使用，保持默认不加载 |

---

## 核心补丁索引

- **GKI 核心补丁（`scripts/ack-7311-*.patch`）**：
  - `ack-7311-merge.patch` / `ack-7311-icc.patch`：ACK 7.3 与 Linux `v7.3.11` 合并冲突消解及上游 `interconnect` debugfs 修复。
  - `ack-7311-op13-boot.patch` / `ack-7311-op13-nvmem.patch` / `ack-7311-op13-ucsi.patch`：OP13 启动适配、NVMEM 畸形 DT cell 容错与 UCSI 快充握手修复。
  - `ack-7311-op13-memcomp.patch` / `ack-7311-op13-memcomp-fix.patch` / `ack-7311-op13-ksu.patch` / `ack-7311-op13-nomount.patch`：KMI 安全 `memcomp`（含 dedup/recomp 修复）、KernelSU 与 NoMount 接入。
  - `ack-7311-op13-bore.patch` / `ack-7311-op13-bbr3.patch` / `ack-7311-op13-rust-binder.patch` / `ack-7311-op13-f2fs-ptshare.patch` / `ack-7311-op13-mm-arm64-backports.patch` / `ack-7311-op13-fs-gpio-fixes.patch` / `ack-7311-op13-modload-order.patch`：BORE、BBRv3、Rust Binder 分配器、F2FS、MM/ARM64、FS/GPIO 与二阶段模块校验修复。
  - `ack-7311-op13-autofdo.patch` / `ack-7311-op13-ptshare.patch` / `ack-7311-op13-hans.patch` / `ack-7311-op13-sched.patch`：r4 新增 AutoFDO、PTShare（含 `vms_complete_munmap_vmas` 修复与 arm64 全 ASID TLBI）、HANS 与 7.3 调度栈核心钩子。
- **SM8750 / OPLUS 树外驱动补丁**：
  - `soc-7311.patch`、`media-7311.patch`、`media-7311-drm.patch`、`media-7311-r3.patch`（含 `hw_fence_soccp_listener` `wait_event_idle` 修复）、`vendor-7311.patch`、`audcam-7311.patch`、`sched-7311.patch`（8 个调度模块 7.3 适配）。

---

## 构建入口与脚本索引

按 `configs/sources.lock` 准备全部锁定源码（`mods8750`、`msm8750`、`hmbird` 可通过 `SCHED_SRC` 指向已有缓存目录）：

1. **准备 7.3.11 GKI 源码**：
   ```bash
   bash scripts/prepare_gki_7311.sh          # 合并 ACK 7.3 + Linux v7.3.11 -> src/common
   bash scripts/prepare_op13_gki_7311.sh     # 按序应用全部 OP13 补丁 -> src/common-test4-mc
   ```
2. **全量构建与打包**（在准备好 `src/common-test4-mc`、`out/gki-7311-release` 与 `port/{soc,media,vendor,audcam}` 后）：
   ```bash
   bash scripts/build_release_7311.sh
   ```
   依次执行：
   - 构建并校验 `7.3.11-bushi.love` 内核与 GKI 模块（`verify_gki_7311.py`）。
   - 分阶段编译、签名并校验 408 个外部驱动：`test_soc_7311.sh` → `test_media_7311.sh` → `test_vendor_7311.sh` → `test_audcam_7311.sh`。
   - 调用 `build_sched_7311.sh` 与 `build_hans_7311.sh` 编译并校验 8 个调度模块与 `oplus_sys_hans.ko`。
   - 生成加载清单并执行 `check_op13_load_7311.py`、GPU/HW Fence 顺序校验、`k618_stage_crc.py --strict`（537 模块全量 CRC 校验）与最终重链配置核对。
   - 生成并验证 `boot-fasttest.img`、`boot-full.img`（AVB）、`AnyKernel3-OP13-7.3.11-bushi.love.zip`（`build_ak3_7311.sh` + `test_ak3.sh`）以及唯一综合附加模块 `bushi_addon-v1.0.0-7.3.11-bushi.love.zip`（`build_cvchg.sh` + `build_uvctl.sh` + `build_addon_7311.py` + `check_addon_7311.py`）。
3. **语法与补丁自检**：
   ```bash
   bash scripts/check_sources.sh
   ```

---

## 交付产物

| 文件 | 说明 |
| --- | --- |
| `AnyKernel3-OP13-7.3.11-bushi.love.zip` | AK3 主刷机包（内置完整生产 cmdline 与 ZSTD initramfs 537 模块驱动层，保留原 `boot` header 与 AVB footer；从 6.18/7.3 升级时请先手动备份当前 boot） |
| `bushi_addon-v1.0.0-7.3.11-bushi.love.zip` | **唯一综合附加模块**（KernelSU WebUI 控制台 + PTShare 状态/开关 + 原厂驱动防覆盖守卫 + `memcomp`/VM/WALT/深度休眠调优 + 温控放宽 + `cvchg v2.4.3` + `uvctl v13.0.0` 默认 A1 2800 mV；安装前请停用 `k618_kernel_tuning` / `bushi_power` / 独立快充解容模块） |
| `boot-fasttest.img` | 未填充 header v4 临时启动镜像（仅用于 `fastboot boot` 快速测试，不改动分区） |
| `boot-full.img` | 96 MiB 完整 header v4 `boot` 分区镜像（含原厂匹配 AVB 测试签名 footer） |
| `SHA256SUMS` | 全部交付产物的 SHA-256 校验表 |

## 相关文档

- [TEST-7.3.11.md](TEST-7.3.11.md) / [TEST-BOOT-7.3.11.md](TEST-BOOT-7.3.11.md)
- [TEST-SOC-7.3.11.md](TEST-SOC-7.3.11.md) / [TEST-MEDIA-7.3.11.md](TEST-MEDIA-7.3.11.md) / [TEST-VENDOR-7.3.11.md](TEST-VENDOR-7.3.11.md) / [TEST-AUDCAM-7.3.11.md](TEST-AUDCAM-7.3.11.md)

## 来源与许可

感谢 [palazik](https://github.com/palazik/op13_kernel_6.18) 的一加 13 移植与构建框架、[JiaqiLi404](https://github.com/JiaqiLi404/android_kernel_618_for_sm8550) 的 SM8550 参考移植、[OnePlusOSS](https://github.com/OnePlusOSS) 和 [Android Common Kernel](https://android.googlesource.com/kernel/common) 提供的源码。

感谢 [JlANBA / Shaosu](https://github.com/JlANBA/op13_kernel_6.18) 的驱动适配、HMBird II 驱动移植与 AK3/控制台相关工作，以及 [walunt236](https://github.com/walunt236/op13_kernel_6.18) 的性能优化与 Memcomp 补丁。

其他组件包括 [KernelSU](https://github.com/tiann/KernelSU)、[NoMount](https://github.com/maxsteeel/nomount)、[Hybrid-Mount](https://github.com/Hybrid-Mount/meta-hybrid_mount)、[AnyKernel3](https://github.com/osm0sis/AnyKernel3) 和 [aapplle](https://github.com/aapplle) 的恒压充电（[op13-cvchg](https://github.com/aapplle/op13-cvchg)）与电池解容模块（[op13-battery-unlock](https://github.com/aapplle/op13-battery-unlock)）。更多历史贡献见 [上游致谢](https://github.com/palazik/op13_kernel_6.18/blob/0866296accea2ccad3e0bd71e4a934b30d217932/README.md#credits)。

本项目遵循 [GPL-2.0](LICENSE)。第三方组件遵循各自的许可证，原始版权和补丁署名归相应作者所有。
