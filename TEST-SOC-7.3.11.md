# 一加 13 PJZ110 · SM8750 驱动实验

**仅供本地开发，禁止刷机。** 本轮使用与上一阶段相同的 7.3.11-bushi.love-test1 ARM64 Image。未运行 ColorOS，未操作手机，未集成 KernelSU、NoMount 或一加全部专有驱动。这里的外置模块只能配合本轮 GKI 构建做实验。

## 269 个原始目标的去向

| 处理结果 | 数量 | 检查范围 |
|---|---:|---|
| 适配厂商源码并生成外置模块 | 248 | 含 boot_stats 和重命名的 PM8008 平台驱动 |
| 由 ACK 源码单独编译 | 1 | qcom-rng 使用 7.3 硬件随机数驱动，仅支持具备硬件随机数能力的设备 |
| 使用现有 GKI 模块 | 5 | cfg80211、mac80211、coresight、coresight-funnel、coresight-replicator，未在本轮装载 |
| 暂缓 | 15 | 13 个 CoreSight 扩展、mem-hooks、qti_thermal_vendor_hooks |

最初 54 个编译失败的目标中，48 个现在由厂商源码编译并在虚拟机加载，3 个由 GKI 提供，3 个暂缓。其余 12 个暂缓目标此前仅能生成对象。逐项明细见 targets.tsv。

## 复测记录

- 使用 EXP3 的独立 SoC 源码和生成的 Kbuild 配置快照。适配后的 SoC 仓库提交为 904e3bd593a9a16ff2e3b6ecc53bc39193348d5e。未使用 EXP3 的二进制模块或密钥。
- 两次从空目录构建，严格 modpost 和 depmod 检查通过。249 个外置模块均通过 ARM64、vermagic、GKI 签名证书验签和 11,662 项导入 CRC 比对。与 132 个 GKI 模块合计 381 个模块，依赖无环，规范化名称无冲突。qcom-pm8008-regulator 改名为 qcom-pm8008-platform，保留独立的 qcom_pm8008-regulator。后续更新设备加载清单时需要使用新名称。
- 两轮 Module.symvers、导入计数、依赖表及 ELF 代码段一致。249 个 ELF 的构建标识均有变化，gh_arm_drv 的只读数据另含不同的构建路径。签名文件哈希以最终一轮 verified.tsv 为准。完整构建仍有 8 条未使用的函数或变量警告，30 个模块缺 MODULE_DESCRIPTION。
- 全量测试 soc-full-final.log 如实保留 FAIL。249 个外置模块中有 248 个成功插入。boot_stats 在查找 qcom,msm-imem-boot_stats 时失败并返回 ENODEV，后续还需要 qcom,mpm2-sleep-counter。QEMU virt 不提供这些节点。该测试没有伪造设备节点或修改驱动返回值。
- 仅排除 boot_stats 的 soc-virt-final.log 通过，检查加载清单、三个 Binder 协议版本、ICC 调试节点、tcp_bbr 装卸和正常关机。两个 QRTR 套接字成功绑定、连接、收发并核对地址和数据。没有测试外部调制解调器。除 tcp_bbr 外未测试卸载。
- 模块进入 /proc/modules 只说明模块初始化返回成功。日志仍有 DebugSymbol 找不到节点、Gunyah 版本未知、共享内存桥与 ADCI 线程初始化失败、msm_perf 返回 -517、Minidump 等待探测。没有验证 UFS 存储读写、SMMU 映射、PCIe 中断、时钟电压、显示、温控和实际硬件探测。

## 移植边界

- ACK 的 CoreSight 路径和回调结构有变化。保留 GKI 核心，暂缓 13 个依赖旧结构的扩展。ACK 未提供可用的 SEA 修复和温控挂起回调，未启用对应厂商模块。当前使用 ACK 的异常和温控处理。
- 7.3 时钟框架已移除旧版启动时钟保持接口。保留电压代理撤票，未验证屏幕和 GPU 启动交接。互连使用厂商的五组带宽投票定义，仍需核对设备树与实际固件。
- I3C 仅实现原驱动支持的 SDR 传输。UCSI 暂不支持带 MESSAGE_OUT 的命令。FunctionFS 日志删除三个在当前 Image 中没有独立符号的探针。原厂系统的加载清单、设备树和启动顺序仍需适配。

## 本地复现

先按 TEST-7.3.11.md 准备同一内核和 GKI 模块。测试脚本默认读取项目同级的 port/soc 仓库。也可从本地 soc-7311.bundle 克隆到新目录并设置 SOC_BASE。基线提交固定为 d46605817eb914bbda210c507bf4771bd5693d1b，脚本在新目录中应用补丁。测试需要 Ubuntu 的 kmod、OpenSSL 和对应 ARM64 编译环境。

```bash
cd /home/bushi/kernel/build-7.3.11/kernel
set -o pipefail
bash scripts/test_soc_7311.sh out/modules-7311.BciCcN | tee ../logs/next-soc.log
export SOC_STAGE=$(awk '/^Verified stage: / {print $3}' ../logs/next-soc.log)
test -d "$SOC_STAGE" || exit 1
SOC_MODULES=virt bash ../virt.sh
# 全量测试预期会因 boot_stats 缺少设备而返回非零
SOC_MODULES=all bash ../virt.sh > ../logs/next-all.log 2>&1
python3 -I scripts/report_soc_7311.py ../probe/objects.tsv "${SOC_STAGE%/stage}" ../logs/next-all.log
```

本机最终输出为 kernel/out/soc-7311.rGnucv，stage 下为签名模块，soc 下为独立构建目录。Windows 副本中的 soc-modules.tar.gz 只包含外置模块，配套 Image 和 GKI 模块保留在原 GKI-ONLY 目录。未导出私钥。
