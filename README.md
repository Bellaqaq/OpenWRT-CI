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

固件每半个月（每月1号和15号）自动编译。

固件信息里的时间为编译开始的时间，方便核对上游源码提交时间。

当前仓库的自动编译只保留 QUALCOMMAX / IPQ60XX 的两个配置。

# ZN-M2 重编译说明

仓库已包含 IPQ60XX 的 `zn_m2` 设备配置：

- 每半个月的自动编译会在 `IPQ60XX-WIFI-YES`、`IPQ60XX-WIFI-NO` 两个配置中同时包含 `zn_m2`，其中 `IPQ60XX-WIFI-NO` 会关闭 Wi-Fi；手动运行 **QCA-ALL** 也会编译这两个配置。
- 只编译 `zn_m2` 时，使用专用配置 `Config/ZN-M2.txt`。该配置已加入 `WRT-TEST` 工作流的手动选项，目标为 `qualcommax / ipq60xx / zn_m2`；它按本机用途关闭 ath/ath11k 驱动和无线固件，生成不含 Wi-Fi 支持的固件。

## 手动编译

> 前提：包含 `Config/ZN-M2.txt` 和最新工作流的提交已推送到仓库默认分支；`workflow_dispatch` 手动入口只对默认分支生效。

1. 在 GitHub 仓库的 **Actions** 页面打开 **WRT-TEST**，点击 **Run workflow**。
2. 按以下参数填写：
   - **CONFIG**：`ZN-M2`
   - **SOURCE**：`VIKINGYFY/immortalwrt`
   - **BRANCH**：`owrt`
   - **PACKAGE**：不需要额外插件时留空；需要时按 `CONFIG_PACKAGE_插件名=y` 填写，多个用 `\n` 分隔。
   - **KMODS**：默认 `true`。固件按原配置编译完成后，再单独编译全部可用的内核模块；这些模块不会加入固件。
   - **TEST**：默认值为 `true`，只输出配置文件、不编译固件；要生成固件必须改为 `false`。
3. 点击 **Run workflow** 后等待任务结束。
4. 编译完成后，在仓库的 **Releases** 页面找到本次运行创建的标签（形如 `ZN-M2-VIKINGYFY-owrt-<日期>`），下载其中的 `zn_m2` 镜像。固件文件名包含 `qualcommax-ipq60xx-zn_m2-squashfs` 和 `-none-` 片段；这里使用专用配置关闭 Wi-Fi 驱动，不需要配置无线。
5. `KMODS=true` 时，同一个 Release 还会附带 `kmods-ZN-M2-VIKINGYFY-owrt-<日期>.tar.gz`。压缩包内是本次内核版本对应的 `kmod-*` 和 `kernel*` 原始 `.ipk`/`.apk` 包，供需要时单独安装；它们不会安装进本次固件。不需要时可把 **KMODS** 改为 `false`。
6. 需要排查构建问题时，可下载 `TEST=false` 运行的 **Artifacts** 中的 `build-reports-ZN-M2-VIKINGYFY-<尝试次数>`；全量内核模块压缩包也作为 `all-kmods-ZN-M2-VIKINGYFY-<尝试次数>` 单独保留 7 天。

`TEST=true` 时不会执行 `make download` 和固件编译；确认配置无误后，必须用 `TEST=false` 再运行一次才能得到固件。

## 全矩阵手动编译

**QCA-ALL** 也支持手动运行，其矩阵包含 `IPQ60XX-WIFI-YES` 和 `IPQ60XX-WIFI-NO`，两者都包含 `zn_m2`。它的 `TEST` 输入默认是 `false`，会直接编译；只想确认配置时请手动改为 `true`。它的 **KMODS** 默认是 `false`，需要全量内核模块包时手动改为 `true`。只编译 `zn_m2` 时优先使用上面的 **WRT-TEST**，可减少无关设备的编译时间。

## 下载与刷写

- 已有 OpenWrt/ImmortalWrt 系统时使用 `*-sysupgrade.bin`，可通过 LuCI 的“系统 → 备份/升级”或 SSH 的 `sysupgrade` 升级。
- 设备已安装支持网页刷机的 U-Boot 时，首次刷入或救砖使用 `*-factory.ubi`；从原厂固件开始时，先按对应 U-Boot 的流程准备过渡环境。本仓库不编译 U-Boot，刷写前请核对自己的 U-Boot 型号和操作说明。
- 仅在同一仓库构建的固件之间升级时，可按需选择保留配置；首次从其他固件切换时，建议不保留配置。
- 旧 Release 会在每半个月的清理任务中删除，下载固件请及时保存到本地。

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
