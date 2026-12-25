# 一加 13 PJZ110 · GPU、显示与触摸 7.3.11 实验

**仅供本地开发与 QEMU 验证，禁止刷机。** 本轮使用独立构建的 `7.3.11-bushi.love-test2` ARM64 Image，保留 `test1` 镜像不动。未运行 ColorOS，未操作手机，未集成 Wi-Fi/蓝牙/相机/充电/音频、KernelSU、NoMount 或其余一加专有驱动。这里的外置模块只能配合 `test2` GKI 镜像做实验。

## 阶段变更概要

| 组件 | 结果 | 说明 |
|---|---:|---|
| `test2` GKI 内核 | 1 Image + 132 模块 | 基于同一 ACK 7.3.11 源码树（`02acd9f48d89`），仅通过 `configs/Kconfig.7311-media` 补齐 `CONFIG_DRM_CLIENT=y` 与 `CONFIG_DRM_DISPLAY_HELPER=y` |
| SM8750 SoC 外置模块 | 249 模块 | 新增 5 处 Linux 7.3 `bitmap_find_next_zero_area()` 越界哨兵修复（SMMU `dma-mapping-fast.c` 3 处、PCIe `pcie-qcom-ecam.c` 1 处、MPAM `cpu_mpam.c` 1 处） |
| 多媒体 / 显示 / 板级 / 触摸 | 36 新增模块 | 15 个子目录严格链接：Adreno 830 `msm_kgsl.ko`、SM8750 + 一加 22 个扩展对象的 `msm_drm.ko`、Synaptics SPI HBP `oplus_bsp_synaptics_tcm2.ko` 及其依赖 |
| 总计外置模块 | 285 模块 | 与 132 个 GKI 模块合计 417 个模块，depmod 无环无冲突，全部通过 GKI 签名证书与 14,801 项版本化导入校验 |

## 验证与复测记录

- **内核镜像**：`7.3.11-bushi.love-test2` `Image` 共 45,298,176 字节，SHA256 为 `02d63be7f435bd96f219fdcf8fd7210cbd54199847643a8ab49620b0513fba9d`。与 `test1` `.config` 对比仅包含版本后缀与 `CONFIG_PJZ110_EXTERNAL_DRM`、`CONFIG_DRM_CLIENT`、`CONFIG_DRM_DISPLAY_HELPER` 变更。核心启动回归 `virt-core-t2.log` 通过。
- **源码与补丁基线**：
  - SoC 适配提交 `b9a38ef2e8d36abec97262e68a7bc7b53d238448`（对应 `scripts/soc-7311.patch` 与 `port/soc-test2.bundle`），249 模块、11,662 项版本化导入全部通过。
  - 多媒体/显示/板级/触摸适配提交 `14aaf2831be0d7a462188cae73e85e0d3b22b2cf`（对应 `scripts/media-7311.patch` 与 `port/media-panel-test2.bundle`），由干净归档（基线 `2789f84d9b1f` + `636eed8b29e9:touch`）应用补丁从零编译，15 个子目录全部 `rc=0`。
- **关键模块静态核对**（`scripts/check_media_7311.py`）：
  - `msm_kgsl.ko`：79 个对象（含 `adreno_gen8.o`、`adreno_gen8_gmu.o`、`adreno_gen8_hwsched.o`、`kgsl_timeline.o`，不含 `kgsl_reclaim.o` 与 `CONFIG_QCOM_KGSL_USE_SHMEM`），536 项导入，引用 `dma_fence_wait_any_timeout`、`dma_fence_wait_timeout`、`synx_signal`。
  - `msm_drm.ko`：151 个显示对象名，包含 22 个一加 SM8750 扩展对象（`oplus_adfr.o`、`oplus_display_bl.o`、`oplus_display_pwm.o`、`oplus_onscreenfingerprint.o`、`oplus_display_notify_tp.o` 等），802 项导入，引用 `drm_dp_dpcd_read`、`drm_client_init`、`is_project`、`touchpanel_event_register_notifier`、`drm_atomic_helper_bridge_create_state`。
  - `oplus_bsp_synaptics_tcm2.ko`：190 项导入，保留 `of:N*T*Csynaptics,tcm-spi-hbp` 设备树别名，引用 `of_drm_find_panel` 与 `drm_panel_put`（释放 7.3 面板引用计数），工作队列显式传入 `WQ_PERCPU`。
  - 保留 SoC 阶段 7.3 `qcom-rng.ko`，未混入旧版 `qrng_dlkm.ko`。
  - 15 份多媒体/触摸构建日志共 470 条告警（447 条 `-Wmissing-prototypes`、10 条 `missing MODULE_DESCRIPTION`、7 条旧头文件 `#pragma message`、3 条 `-Wunused-variable`、3 条 `-Wunused-function`），无语义/类型/生命周期告警。
- **虚拟机自检与全量装载**（`scripts/report_media_7311.py` 对账通过）：
  - 仅虚拟机运行的 `pjz110_selftest.ko` 通过（`PJZ110 bitmap and DMA fence tests passed`），实测位图耗尽返回 `size` 哨兵、以及 KGSL 单个/任意/全部时间线等待与旧版 `num_pending=1` 语义。
  - 全量测试 `panel-t2-all.log` 如实保留 `GKI7311: FAIL`（283/285 装载成功）。仅 `boot_stats.ko`（缺少 `qcom,msm-imem-boot_stats` 返回 `ENODEV`）和 `ipclite_test.ko`（`Unable to load global partition information` 返回 `EINVAL`）失败，未伪造硬件节点或修改驱动返回值。
  - 排除上述两项的 `panel-t2-virt.log` 返回 `GKI7311: PASS`（283/283 装载成功），零 `WARNING:` / `BUG:` / `Oops:` / `Kernel panic` / `CFI failure` / `Unknown symbol`。同时通过三个 Binder 协议 8、ICC 调试节点、`tcp_bbr` 装卸、QRTR 双端点收发与正常关机。
  - 串口日志记录到 `DRIVER KGSL Ready`、`[drm] oplus display ops init`、`/proc/oplus_display created`、`oplus display notify tp ops init`、`synaptics-s3910` SPI/platform 驱动注册；`synx` 因虚拟机无全局共享内存回退到本地模式并初始化成功。

## 移植边界与未覆盖范围

- 模块成功进入 `/proc/modules` 仅证明符号、签名、ABI 与初始化路径在 QEMU virt 下未出错，**未验证任何物理硬件探测**：包括 Adreno 830 渲染/GMU/SMMU、DSI/DP 亮屏与高刷、Synaptics SPI 中断与报点、一加亮息屏通知联动、以及原厂设备树和加载顺序。
- 尚未适配 ColorOS 17 用户态（Vulkan/OpenGL/SurfaceFlinger/HAL）、Vendor Hooks、充电与电池管理、Wi-Fi/蓝牙/5G、相机、音频、指纹，以及 KernelSU / NoMount。

## 本地复现

```bash
cd /home/bushi/kernel/build-7.3.11/kernel
set -o pipefail
VARIANT=test2 JOBS=10 bash scripts/test_gki_7311.sh | tee ../logs/next-gki-t2.log
gki=$(awk '/^Installed modules: / {print $3}' ../logs/next-gki-t2.log)
VARIANT=test2 bash scripts/test_soc_7311.sh "$gki" | tee ../logs/next-soc-t2.log
soc_stage=$(awk '/^Verified stage: / {print $3}' ../logs/next-soc-t2.log)
bash scripts/test_media_7311.sh "${soc_stage%/stage}" | tee ../logs/next-media-t2.log
media_stage=$(awk '/^Verified media stage: / {print $3}' ../logs/next-media-t2.log)
media_work="${media_stage%/stage}"
# 全量装载预期因 boot_stats 与 ipclite_test 缺少虚拟机硬件节点返回非零
bash scripts/virt_media_7311.sh "$media_work" all > ../logs/next-media-all.log 2>&1 || true
bash scripts/virt_media_7311.sh "$media_work" virt > ../logs/next-media-virt.log 2>&1
python3 -I scripts/report_media_7311.py "$media_work" ../logs/next-media-all.log ../logs/next-media-virt.log
```

本机最终输出位于 `kernel/out/gki-7311-test2`、`kernel/out/soc-7311.AtDqnv` 与 `kernel/out/media-7311.8KnYAe`。打包产物仅包含公开证书、镜像、签名模块、补丁/bundle 与日志，未导出签名私钥。
