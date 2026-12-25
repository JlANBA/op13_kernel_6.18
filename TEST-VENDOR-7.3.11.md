# 一加 13 PJZ110 · 一加专有驱动、原厂充电与无线/视频/数据通路 7.3.11 实验（test3）

**仅供本地开发与 QEMU 验证，禁止刷机。** 本轮沿用已验证的 `7.3.11-bushi.love-test2` ARM64 GKI 镜像（无需重编内核），在 `test2`（249 SoC + 36 多媒体/显示/触摸 = 285 外置模块）基础上新增 **56 个一加与高通核心外设模块**，合计 **341 个签名外置模块 + 132 个 GKI 模块 = 473 个模块**。尚未集成音频（47 模块）、相机（2 模块）、WALT/HMBird 调度与 ColorOS Vendor Hooks、KernelSU / NoMount，未运行 ColorOS，未操作手机。

## 新增 56 个模块分组概要

| 批次 / 分组 | 数量 | 核心模块 |
|---|---:|---|
| 一加首阶段启动与 Manifest | 2 | `bootloader_log.ko`、`oplus_mdmfeature.ko`（提供 `/proc/oplusManifest/network_manifest`） |
| 反馈与异常上报 | 3 | `kernel_fb.ko`、`oplus_mm_kevent.ko`、`oplus_mm_kevent_fb.ko` |
| 三段式静音键与磁吸保护壳 | 7 | `oplus_bsp_tri_key.ko`、`oplus_ak09970.ko`、`oplus_magcvr_notify.ko`、`oplus_magnetic_cover.ko`、`oplus_magcvr_{ak09973,mkh100a,mxm1120}.ko` |
| 超声波指纹与安全基础 | 2 | `oplus_secure_common.ko`、`oplus_bsp_uff_fp_driver.ko` |
| 线性马达与触觉反馈 | 2 | `haptic_feedback.ko`、`oplus_haptic.ko` |
| 传感器与红外遥控 | 5 | `oplus_sensor_{deviceinfo,feedback,interact,ir_core,kookong_ir_spi}.ko` |
| NFC 与安全元件 | 4 | `oplus_nfc.ko`、`nxp-nci.ko`、`stm_nfc_i2c.ko`、`stm_st54se_gpio.ko` |
| 电源监控、休眠统计与同步 | 6 | `oplus_power_hook.ko`、`oplus_rpmh_statics.ko`、`oplus_standby_netlink.ko`、`oplus_subsys_sleep_monitor.ko`、`oplus_mdmrst.ko`、`oplus_sync_fence.ko` |
| **一加原厂充电与电池栈** | **6** | `oplus_cfg.ko`、`ufcs_class.ko`、`test_kit.ko`、**`oplus_chg_v2.ko`**（100W SUPERVOOC / UFCS / 无线 / 双电芯）、`oplus_gauge_i2c_rst.ko`、`oplus_wireless_pen.ko` |
| 高通 SPU、视频编解码与 EVA | 4 | `spcom.ko`、`spss_utils.ko`、`msm_video.ko`、`msm_eva.ko` |
| 高通 DataIPA 与 RMNET 数据通路 | 7 | `smem_mailbox.ko`、`gsim.ko`、`rmnet_mem.ko`、`ipam.ko`、`ipanetm.ko`、`rmnet_ctl.ko`、`rmnet_core.ko` |
| 高通 Wi-Fi 7 与蓝牙电源 | 8 | `cnss_utils.ko`、`cnss_prealloc.ko`、`cnss_nl.ko`、`cnss_plat_ipc_qmi_svc.ko`、`wlan_firmware_service.ko`、`cnss2.ko`、**`qca_cld3_peach_v2.ko`**、`btpower.ko` |

## 主要 Linux 7.3 接口适配（42 文件，+276 / -119 行）

- **网络与 QMI 套接字**：`kernel_connect()` 参数类型由 `struct sockaddr *` 适配为 `struct sockaddr_unsized *`（`ipam`、`cnss2`、`qca_cld3_peach_v2`）。
- **原厂充电与安全验签**：`struct public_key_signature` `.digest`/`.digest_size` 迁移至 `.m`/`.m_size` 并零初始化结构体（`oplus_cfg`、`oplus_debug_auth`）；`alarm_start_relative()` 迁移至 `alarm_start_timer(..., true)`（`oplus_mms_wired`）；为 `oplus_chg_v2` 添加 `MODULE_IMPORT_NS("IIO_CONSUMER")`。
- **Wi-Fi 7 与 CNSS 平台**：`in_irq()` 迁移至 `in_hardirq()`；补充 `<linux/hex.h>` 引入 `hex_to_bin`/`hex2bin`/`mac_pton`；`qdf_crypto` 从 `struct crypto_aes_ctx`/`aes_expandkey` 迁移至 7.3 `struct aes_enckey`/`aes_prepareenckey`；`hrtimer_callback_running()` 适配为 `hrtimer_active(hrtimer) && !hrtimer_is_queued(hrtimer)`；`cfg80211_ops::tx_control_port` 末参数适配 `u64 cookie`；`cnss2` 的 `thermal_of_cooling_device_register` 补齐 `cdev_id = 0`；移除 7.3 不存在的 `skb->__kabi_reserved2` 访问。
- **工作队列与内核基础**：审计全部 56 模块，为 4 处缺少 `WQ_PERCPU`/`WQ_UNBOUND` 的 `alloc_workqueue()` 补齐 `WQ_PERCPU`（含 QEMU 实测捕获的 `rmnet_mem`，以及 `qmi_rmnet`、`nfc_vbat_monitor`、`btpower`）；替换已移除的 `strncpy()`（按调用语义分别采用 `strscpy()` 或 `memcpy()`）；修复 `bootloader_log` `void` remove 回调及 section mismatch；为 `oplus_sync_fence` 独立定义 `oplus_sync_trace` 避免与内建 `CONFIG_SW_SYNC` 发生 BTF 冲突；处理 `oplus_power_hook` 包含 `fs/proc/internal.h` 时的 `PROC_ENTRY_PERMANENT` 静态断言。

## 验证与复测记录

- **源码基线与补丁**：独立仓库 `port/vendor` 基线提交 `09356f66c2c06bce50221ac82d0232955e648077`（树哈希 `bc4d88af4929`），适配提交 `9462a8f550b391b58b04a2236adc2c77c5d8cc0b`（对应 `scripts/vendor-7311.patch` 与 `port/vendor-test3.bundle`），源码内零残留 `build-exp3` 路径引用。
- **空目录干净重编与签名核验**（`out/vendor-7311.ZBNWSB`）：
  - 56/56 模块全部 `OK`，`depmod` 零告警。
  - **341 个 ARM64 外置模块**全部通过 GKI 签名证书验签、**19,168 项**版本化导入 CRC 核对、以及 **473 个模块**无环依赖图校验。
  - `check_vendor_7311.py` 确认关键符号导入无误，含 `oplus_mdmfeature.ko`（`qcom_smem_get`，非空桩）、`oplus_chg_v2.ko`（367 导入：`alarm_start_timer`/`iio_channel_get`/`public_key_verify_signature`/`oplus_cfg_register`/`ufcs_get_ufcs_device`）、`qca_cld3_peach_v2.ko`（588 导入：`cnss_wlan_register_driver`/`cfg80211_connect_done`/`aes_prepareenckey`/`aes_encrypt`/`mac_pton`）、`cnss2.ko`（388 导入）、`ipam.ko`（386 导入）、`msm_video.ko`（256 导入）、`msm_eva.ko`（254 导入）。
  - 56 份构建日志共 506 条编译/modpost 告警（475 条 `-Wmissing-prototypes`、15 条 `missing MODULE_DESCRIPTION`、5 条 `-Wunused-function`、4 条 `-Wenum-compare`、4 条 `-Wmacro-redefined`、2 条 `-Wunused-variable`、1 条 `-Wunused-but-set-parameter`）。
- **QEMU 虚拟机全量与兼容装载**（`scripts/report_vendor_7311.py` 对账通过）：
  - `vendor-t3-all.log`（全量装载，自动拉起 GKI 依赖 `rfkill.ko` 与 `cfg80211.ko`）：**332/343 装载成功**，如实保留 `GKI7311: FAIL`。仅 11 个依赖虚拟机缺失硬件 DT 节点（或直接依赖 CNSS 平台）的模块失败：`boot_stats`、`ipclite_test`、`oplus_rpmh_statics`、`cnss_utils`、`cnss_prealloc`、`cnss_plat_ipc_qmi_svc`、`wlan_firmware_service`、`cnss_nl`、`btpower`、`cnss2`、`qca_cld3_peach_v2`。
  - `vendor-t3-virt.log`（排除上述 11 项）：**330/330 装载成功**，返回 **`GKI7311: PASS`**，零 `WARNING:` / `BUG:` / `Oops:` / `Kernel panic` / `CFI failure` / `Unknown symbol`。
  - 串口日志确认 `oplus_chg_ic_class init`、`oplus_mms_class init`、`adsp_voocphy_init`、`mdmfeature_init ret = 0 done`、`RNDIS_IPA module is loaded.`、`oplus_bsp_uff_fp_driver`、`aw_haptic`/`sih_haptic`、NXP/ST NFC、`[power_hook] all module init successfully!` 以及全部自检（`PJZ110 bitmap and DMA fence tests passed`、三路 Binder protocol 8、ICC debugfs、`tcp_bbr`、QRTR 双端点收发）通过。

## 移植边界与后续待办

- 虚拟机验证仅覆盖符号、签名、ABI 与无硬件探测路径，**未验证任何物理硬件探测与真实充电/射频/无线通信**。
- `oplus_chg_comm.c`、`oplus_cps8601.c`、`oplus_tri_key.c`、`fp_driver.c`、`oplus_ssc_interact.c` 调用 `of_drm_find_panel()` 后尚未在 remove 路径补齐 `drm_panel_put()`（常规运行不卸载，后续真机前应一并收紧）。
- 下一阶段剩余核心模块：高通音频（47 模块）、相机（`camera.ko` / `camera_extension.ko`）、WALT/HMBird 调度与 ColorOS Vendor Hooks、以及 KernelSU / NoMount。

## 本地复现

```bash
cd /home/bushi/kernel/build-7.3.11/kernel
set -o pipefail
bash scripts/test_vendor_7311.sh out/soc-7311.AtDqnv out/media-7311.8KnYAe | tee ../logs/next-vendor-t3.log
vendor_stage=$(awk '/^Verified vendor stage: / {print $4}' ../logs/next-vendor-t3.log)
vendor_work="${vendor_stage%/stage}"
# 全量装载预期因 11 个硬件节点缺失模块返回非零
bash scripts/virt_vendor_7311.sh "$vendor_work" all > ../logs/next-vendor-all.log 2>&1 || true
bash scripts/virt_vendor_7311.sh "$vendor_work" virt > ../logs/next-vendor-virt.log 2>&1
python3 -I scripts/report_vendor_7311.py "$vendor_work" ../logs/next-vendor-all.log ../logs/next-vendor-virt.log
```
