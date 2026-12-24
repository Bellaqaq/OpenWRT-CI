# 高质量<免费>交流群

[IPQ技术讨论群](https://qm.qq.com/q/v7nMhzB4oU)

# 高质量<付费>中转站

[Krill-Code](https://www.krill-code.com/register?invite=959NHQCZGT)

# 本地编译器

https://github.com/VIKINGYFY/OWRT-Tools.git

# 自用修改版插件

https://github.com/VIKINGYFY/packages.git

# OpenWRT-CI

官方版：

https://github.com/immortalwrt/immortalwrt.git

自用版：

https://github.com/VIKINGYFY/immortalwrt.git

# U-BOOT

高通版-沉心：

https://github.com/chenxin527/uboot-qsdk12.5-build.git

高通版-小猪：

https://github.com/1980490718/u-boot-2016.git

联发科-全新版：

https://github.com/VIKINGYFY/UBOOT-CI/releases

联发科-官方版：

https://drive.wrt.moe/uboot/mediatek

# 固件简要说明

固件、Release 清理和缓存清理全部在 GitHub Actions 中手动运行，不再定时触发。

固件信息里的时间为编译开始的时间，方便核对上游源码提交时间。

当前仓库只保留 `ZN-M2` 的正式构建入口，并提供标准版和内核 eBPF/DAE 版。

# ZN-M2 重编译说明

正式构建使用 **QCA-ALL**，固定源码为 `VIKINGYFY/immortalwrt` 的 `owrt` 分支，目标是 `qualcommax / ipq60xx / zn_m2`：

- `ZN-M2`：标准版，使用 `Config/ZN-M2.txt`，不启用内核 eBPF/DAE 支持。
- `ZN-M2-DAE`：内核版，使用 `Config/ZN-M2-DAE.txt`，启用 BTF、BPF events、cgroup BPF、XDP sockets 和 DAE 所需 kmod，并安装上游 `dae` 与 `luci-app-dae`。

两个配置都按本机用途关闭 ath/ath11k 驱动和无线固件，生成不含 Wi-Fi 支持的固件。

**WRT-TEST** 仅用于临时配置测试，不用于 ZN-M2 的正式固件或全量 kmod 打包。

## 手动编译

> 前提：包含 `Config/ZN-M2.txt` 和最新工作流的提交已推送到仓库默认分支；`workflow_dispatch` 手动入口只对默认分支生效。

1. 在 GitHub 仓库的 **Actions** 页面打开 **QCA-ALL**，点击 **Run workflow**。
2. 按以下参数填写：
   - **PACKAGE**：不需要额外插件时留空；需要时按 `CONFIG_PACKAGE_插件名=y` 填写，多个用 `\n` 分隔。
   - **KMODS**：默认 `true`。固件按原配置编译完成后，再单独编译全部可用的内核模块；这些模块不会加入固件。
   - **TEST**：默认 `false`，直接生成固件；只想检查配置时可改为 `true`。
3. 点击 **Run workflow** 后等待任务结束。
4. 编译完成后，在仓库的 **Releases** 页面找到标题带 `-无WiFi` 后缀的发布（标签形如 `ZN-M2-VIKINGYFY-owrt-<日期>`，标题与正文首行均标注无 Wi-Fi 构建），下载其中的 `zn_m2` 镜像。固件文件名包含 `qualcommax-ipq60xx-zn_m2-squashfs` 和 `-none-` 片段；这里使用专用配置关闭 Wi-Fi 驱动，不需要配置无线。
5. `KMODS=true` 时，同一个 Release 还会附带 `kmods-ZN-M2-VIKINGYFY-owrt-<日期>.tar.gz`。压缩包内是本次内核版本对应的 `kmod-*` 和 `kernel*` 原始 `.ipk`/`.apk` 包，供需要时单独安装；它们不会安装进本次固件。不需要时可把 **KMODS** 改为 `false`。
6. 需要排查构建问题时，可下载 `TEST=false` 运行的 **Artifacts** 中的 `build-reports-ZN-M2-VIKINGYFY-<尝试次数>`；全量内核模块压缩包也作为 `all-kmods-ZN-M2-VIKINGYFY-<尝试次数>` 单独保留 7 天。

`TEST=true` 时不会执行 `make download`、固件编译或全量 kmod 打包。

## 下载与刷写

- 已有 OpenWrt/ImmortalWrt 系统时使用 `*-sysupgrade.bin`，可通过 LuCI 的“系统 → 备份/升级”或 SSH 的 `sysupgrade` 升级。
- 设备已安装支持网页刷机的 U-Boot 时，首次刷入或救砖使用 `*-factory.ubi`；从原厂固件开始时，先按对应 U-Boot 的流程准备过渡环境。本仓库不编译 U-Boot，刷写前请核对自己的 U-Boot 型号和操作说明。
- 仅在同一仓库构建的固件之间升级时，可按需选择保留配置；首次从其他固件切换时，建议不保留配置。
- 需要清理旧 Release 或缓存时，手动运行 **Auto-Clean** 或 **Cache-Clean**；它们不会定时执行。

# 目录简要说明

workflows——自定义CI配置

Scripts——自定义脚本

Config——自定义配置

## Star History

<a href="https://www.star-history.com/?repos=vikingyfy%2Fopenwrt-ci&type=date&legend=top-left">
 <picture>
   <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/chart?repos=vikingyfy/openwrt-ci&type=date&theme=dark&legend=top-left" />
   <source media="(prefers-color-scheme: light)" srcset="https://api.star-history.com/chart?repos=vikingyfy/openwrt-ci&type=date&legend=top-left" />
   <img alt="Star History Chart" src="https://api.star-history.com/chart?repos=vikingyfy/openwrt-ci&type=date&legend=top-left" />
 </picture>
</a>
