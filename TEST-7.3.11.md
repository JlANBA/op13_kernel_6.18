# 7.3.11-bushi.love-test1 本地 ARM64 GKI 实验

**仅供虚拟机与驱动移植测试。禁止刷入一加 13，也不要把 Image 放进 EXP3 的 AK3。**

第二阶段的 SM8750 模块和 QEMU 结果见 [驱动移植记录](TEST-SOC-7.3.11.md)，第三阶段的 GPU、显示与触摸移植见 [多媒体与触摸移植记录](TEST-MEDIA-7.3.11.md)，第四阶段的一加原厂充电、核心外设与高通无线/视频/数据通路移植见 [一加专有与外设移植记录](TEST-VENDOR-7.3.11.md)，第五阶段的音频、相机、闪光灯、高压马达与 DataRMNET 扩展移植见 [音频与相机移植记录](TEST-AUDCAM-7.3.11.md)。以下是第一阶段的 GKI 基线。

第一阶段只在 ARM64 QEMU virt 中运行最小 initramfs。没有启动 ColorOS、适配设备树和厂商驱动，也没有集成 KernelSU、NoMount 或 EXP3 电池模块。现有仓库的 build_downstream.sh、配置锁和打包脚本仍用于 6.18，不能用来打包此镜像。

## 源码和验证记录

- Google android18-7.3-lts 的 eeb97cbfb69f326d2a90a3de6db6b4c7a95b3bf7 加 Linux v7.3.11 的 5e357b17c0c27529e0b1b9f1cf9abac3050b4d6f。浅克隆使用 ACK 已合入的稳定分支祖先 40e644b33189a8a592e6f3cb6518867a53099b29 进行三方合并。18 个冲突文件中 Binder thread.rs 已具备失败通知和优先级恢复，保留 ACK 实现，另 17 个文件见 scripts/ack-7311-merge.patch。
- 首次虚拟机启动发现两条 debugfs_create_str 警告。ACK 启用的互连测试客户端使用可写字符串，当前接口只允许只读。移植 [Linux 493daf5bf2b9](https://github.com/torvalds/linux/commit/493daf5bf2b9e931c93ef9223c840b0a6bb35474) 后复测两个节点。最终源码树 02acd9f48d89ea3de6ece4e01214f010626d5622，已用两个原始提交在空目录重建核对。
- ARM64 gki_defconfig，4 KiB 页，保留 Rust Binder、Rust Ashmem、CFI、模块版本检查和硬件标签 KASAN。使用 Ubuntu Clang 22.1.2、公开版 Rust 1.98.1、bindgen 0.72.1、pahole 1.31。未使用 Google 预编译工具链或运行官方 GKI 认证测试。
- Image 共 45,097,472 字节，SHA256 为 ef1be2d46383864947429b8f93de06a1ddc5aad47568dcdd474469afdcc8d30f。132 个 ARM64 模块含签名，7,583 项版本化导入与 Module.symvers 一致。
- QEMU 10.2.1、2 个虚拟 CPU、1536 MiB 内存，修复后连续三次启动通过。检查三个 Binder 节点的 BINDER_VERSION 均为 8，互连调试字符串可读写，tcp_bbr 模块可加载和卸载，正常关机。其余模块未逐个加载。
- 使用 EXP3 的 SM8750 SoC 源码副本、生成的 Kbuild 和厂商配置进行对象编译预检，269 个目标中 215 个生成 .o，54 个失败。该检查在首次 GKI 编译期间进行，未执行厂商 modpost、装载或硬件测试。原始目标清单在 probe/objects.tsv。应先适配 clk_ops、syscore、SMMU 和 UFS，再补齐 Wi-Fi、显示、相机等设备功能。

## 本地复现

在独立干净的 Linux 检出目录，预先安装以上工具链及 Rust 的 rust-src 和 rustfmt。使用 git 2.53 的 merge-tree。已准备好的源码可跳过第一条命令。

```bash
bash scripts/prepare_gki_7311.sh
JOBS=10 bash scripts/test_gki_7311.sh | tee build-7311.log
stage=$(awk '/^Installed modules: / { print $3 }' build-7311.log)
python3 -I scripts/verify_gki_7311.py "$stage"
BUSYBOX_ARM64=/path/to/static-arm64-busybox \
BBR_KO="$stage/lib/modules/7.3.11-bushi.love-test1/kernel/net/ipv4/tcp_bbr.ko" \
bash scripts/qemu_gki_7311.sh
```

重编译会生成本地模块签名密钥，镜像哈希可能变化。本机可在 ~/kernel/build-7.3.11 下运行 bash virt.sh 重测交付镜像，启动日志在 kernel/out/virt-7311/serial.log。
