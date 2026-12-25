# 一加 13 PJZ110 · 音频、相机、闪光灯与 DataRMNET 扩展 7.3.11 实验（test3b）

**仅供本地开发与 QEMU 验证，禁止刷机。** 本轮沿用 `7.3.11-bushi.love-test2` ARM64 GKI 镜像，在 `test3`（341 外置模块）基础上新增 **64 个核心外设模块**，合计 **405 个签名外置模块 + 132 个 GKI 模块 = 537 个模块**。至此，一加 13 物理硬件主链路（SoC、Adreno 830 GPU、SM8750+一加显示、Synaptics 触摸、100W 原厂充电、三段式静音键、超声波指纹、马达、NFC、传感器/红外、视频/EVA、Wi-Fi 7、蓝牙、DataIPA/RMNET、全套音频、全套相机与闪光灯）已全部完成 Linux 7.3.11 严格链接与签名验签。

## 新增 64 个模块分组概要

| 分组 | 数量 | 核心模块 |
|---|---:|---|
| Late-SoC 闪光灯与高压马达 | 3 | `leds-qcom-flash.ko`、`leds-qti-flash.ko`、`qcom-hv-haptics.ko`（联动 `oplus_chg_v2`） |
| 高通与一加音频子系统 | 47 | `machine_dlkm.ko`、`lpass_cdc_*_macro_dlkm.ko`、`wcd939x/938x/9378_dlkm.ko`、`wsa883x/884x_dlkm.ko`、`swr_*_dlkm.ko`、`gpr/spf_core/adsp_loader/q6/mbhc/audio_prm/audio_pkt`、`oplus_audio_{aw87xxx,aw882xx,sipa,sipa_tuning,tfa98xx_v6,pa_manager,extend,daemon,netlink}.ko` |
| 蓝牙音频编解码与 FM | 4 | `btfmcodec.ko`、`btfm_slim_codec.ko`、`bt_fm_swr.ko`、`radio_i2c_rtc6226_qca.ko` |
| 相机子系统 | 3 | `oplus_camera_aw37004.ko`、**`camera.ko`**（427 导入）、**`camera_extension.ko`**（188 导入） |
| DataRMNET 硬件加速扩展 | 7 | `rmnet_aps.ko`、`rmnet_offload.ko`、`rmnet_perf.ko`、`rmnet_perf_tether.ko`、`rmnet_sch.ko`、`rmnet_shs.ko`、`rmnet_wlan.ko` |

## 主要 Linux 7.3 接口适配

- **ASoC 7.3 不透明 DAPM 与组件接口**（覆盖 45+ 音频文件）：`snd_soc_kcontrol_component()` → `snd_kcontrol_chip()`、`snd_soc_dapm_kcontrol_widget()` → `snd_soc_dapm_kcontrol_to_widget()`、`snd_soc_component_get_dapm()` → `snd_soc_component_to_dapm()`、`dapm->card` → `snd_soc_dapm_to_card(dapm)`、`dapm->component` → `snd_soc_dapm_to_component(dapm)`、`snd_soc_component_get_bias_level()` → `snd_soc_dapm_get_bias_level(snd_soc_component_to_dapm())`；`aw882xx` 新增 CFI 安全的静态函数指针包装器适配 `snd_soc_register_component` 宏；`wcd-irq`/`wcd9xxx-irq` 迁移 `irq_domain_create_linear()`；`lpass-cdc-wsa*-macro` 迁移 `devm_thermal_of_child_cooling_device_register()`；`sipa.c` 替换 `strncpy()`。
- **相机子系统（`camera.ko` + `camera_extension.ko`）**：
  - `in_irq()` → `in_hardirq()`。
  - `cam_sensor_qup_i3c.c`：`struct i3c_priv_xfer` → `struct i3c_xfer`，`i3c_device_do_priv_xfers()` → `i3c_device_do_xfers(..., I3C_SDR)`。
  - `cam_sync_dma_fence.c`：适配 Linux 7.3 内嵌锁 `struct dma_fence`（`dma_fence_init(..., NULL, ...)`、`dma_fence_lock_irqsave()`/`dma_fence_unlock_irqrestore()`、无返回值 `dma_fence_signal_locked()`）。
  - `cam_compat.c`：在 `dmabuf->name_lock` 保护下以 `kstrndup(..., DMA_BUF_NAME_LEN - 1, GFP_KERNEL)` 实现 `cam_dma_buf_set_name()`（替代 ACK 7.3 移除的 `dma_buf_set_name` 导出）。
  - `cam_trace_custom.c` 改用 `EXPORT_TRACEPOINT_SYMBOL(cam_tracing_mark_write)` 导出 7.3 static-call 符号 `__SCT__tp_func_cam_tracing_mark_write`；`camera_extension` 补齐 `MODULE_IMPORT_NS("IIO_CONSUMER")`。
- **高压马达与 DataRMNET 扩展**：
  - `qcom-hv-haptics.c`：`richtap_file_mmap` 移除对非 shmem 字符设备恒为 0 且触发未导出 `shmem_file` 引用的 `calc_vm_flag_bits(filp, MAP_SHARED)`。
  - `rmnet_perf_udp.c`：`__udp4_lib_lookup()`/`__udp6_lib_lookup()` 移除 Linux 7.3 已删除的 `&udp_table` 参数。
  - `rmnet_wlan_connection.c`：`ipv6_stub->ipv6_dst_lookup_flow()` 改为直调 `ip6_dst_lookup_flow()`。
  - `rmnet_shs_freq.c`：`alloc_workqueue()` 补齐 `WQ_PERCPU`。

## 验证与复测记录

- **源码基线与补丁**：独立仓库 `port/audcam` 基线提交 `9765eb5c8c3059e4e2dcd9ea77665314597ae92e`（树哈希 `129795a8ccb4`），适配提交 `1034b5deefa70f1c9360c5cbefd6308797b42d78`（对应 `scripts/audcam-7311.patch` 与 `port/audcam-test3b.bundle`），零 `build-exp3` 残留路径。
- **空目录干净重编与签名校验**（`out/audcam-7311.5phiM9`）：
  - **64/64** 模块全部 `OK`，`depmod` 零告警。
  - **405 个 ARM64 外置模块**通过 GKI 签名证书验签、**23,316 项**版本化导入 CRC 核对、**537 模块**无环依赖图校验。
  - 64 份构建日志共 557 条告警（主要分布：543 条 `[-Wmissing-prototypes]`、9 条 `missing MODULE_DESCRIPTION`、2 条 `[-Wunused-variable]`、1 条 `[-Wunused-label]`、1 条 `[-Wmacro-redefined]`、1 条 `[-Wsometimes-uninitialized]`），无语义/指针/生命周期告警。
- **QEMU 实测对账**（`scripts/report_audcam_7311.py` 通过）：
  - `audcam-t3b-all.log`：**394/407 装载成功**（含自动拉起的 GKI `rfkill.ko` 与 `cfg80211.ko`），如实保留 `GKI7311: FAIL`。新增 64 模块中 62 个成功装载（含全套 47 音频、全套 3 相机、全套 3 闪光灯/高压马达、全套 7 DataRMNET 扩展），仅 `bt_fm_swr` 与 `btfm_slim_codec` 因依赖虚拟机缺 DT 节点的 `btpower`/`cnss_utils` 级联失败。
  - `audcam-t3b-virt.log`：**392/392 装载成功**，返回 **`GKI7311: PASS`**，零 `WARNING:` / `BUG:` / `Oops:` / `Kernel panic` / `CFI failure` / `Unknown symbol`。

## 迈向真机开机与日用的剩余阶段（test4）

- 硬件外设外置模块主体已齐备；下一阶段聚焦 **ColorOS 17 开机与日用必须项**：
  1. 剩余一加系统模块（DFR/稳定性、存储/网络辅助、内存优化等，按真机需求纳入）与 WALT/HMBird 调度评估；
  2. ColorOS 17 用户态开机所需内核配置与 Vendor Hooks（`android_vh_*`、Binder/冻结/SELinux/一加 HANS）；
  3. 原厂设备树、`vendor_boot`/`vendor_dlkm` 加载清单与模块顺序（含重命名模块 `qcom-pm8008-platform`）对齐；
  4. 集成 KernelSU-LKM / NoMount 并制作首个面向真机的测试包。

## 本地复现

```bash
cd /home/bushi/kernel/build-7.3.11/kernel
set -o pipefail
bash scripts/test_audcam_7311.sh out/soc-7311.AtDqnv out/vendor-7311.ZBNWSB | tee ../logs/next-audcam-t3b.log
audcam_stage=$(awk '/^Verified audcam stage: / {print $4}' ../logs/next-audcam-t3b.log)
audcam_work="${audcam_stage%/stage}"
bash scripts/virt_audcam_7311.sh "$audcam_work" all > ../logs/next-audcam-all.log 2>&1 || true
bash scripts/virt_audcam_7311.sh "$audcam_work" virt > ../logs/next-audcam-virt.log 2>&1
python3 -I scripts/report_audcam_7311.py "$audcam_work" ../logs/next-audcam-all.log ../logs/next-audcam-virt.log
```
