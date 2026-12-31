#!/bin/bash
# SPDX-License-Identifier: MIT
# TYFZA1 专用配置与默认值定制（在 ./wrt 源码根目录执行；时机：Settings.sh 之后、prepare-build-host.sh 与 defconfig 之前）
# 环境变量来自 WRT-CORE：WRT_IP / WRT_SSID / WRT_WORD / WRT_THEME / WRT_NAME / WRT_HOOK_ARGS

set -euo pipefail

WRT_IP=${WRT_IP:-192.168.10.1}
WRT_SSID=${WRT_SSID:-OWRT}
WRT_WORD=${WRT_WORD:-12345678}
WRT_THEME=${WRT_THEME:-vantage}
WRT_NAME=${WRT_NAME:-OWRT}
WRT_HOOK_ARGS=${WRT_HOOK_ARGS:-fttr=true,openclash=true}

hook_flag() {
	local key=$1 def=$2 item
	local -a items=()
	IFS=',' read -ra items <<< "$WRT_HOOK_ARGS"
	for item in "${items[@]}"; do
		case "$item" in
			"$key="*) def=${item#*=} ;;
		esac
	done
	printf '%s' "$def" | tr '[:upper:]' '[:lower:]'
}
FTTR_ON=$(hook_flag fttr true)
OC_ON=$(hook_flag openclash true)
# 参数值兜底：仅接受明确的 true/false，空串或异常值回退到默认开启，避免静默漏掉 FTTR/OpenClash
[ "$FTTR_ON" = "false" ] || FTTR_ON=true
[ "$OC_ON" = "false" ] || OC_ON=true
echo "::notice::TYFZA1 Setup 生效开关: fttr=$FTTR_ON, openclash=$OC_ON (WRT_HOOK_ARGS=$WRT_HOOK_ARGS)"

[[ "$WRT_IP" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Invalid WRT_IP: $WRT_IP" >&2; exit 1; }
[[ "$WRT_THEME" =~ ^[a-z0-9-]+$ ]] || { echo "Invalid WRT_THEME: $WRT_THEME" >&2; exit 1; }

# .config 去重写入辅助，避免 Settings.sh 或重复追加产生同符号多行
cfg_del() {
	local sym=$1
	sed -i "/^${sym}=/d; /^# ${sym} is not set$/d" .config
}
cfg_y() {
	local sym=$1
	cfg_del "$sym"
	echo "${sym}=y" >> .config
}
cfg_n() {
	local sym=$1
	cfg_del "$sym"
	echo "# ${sym} is not set" >> .config
}

cfg_y CONFIG_PACKAGE_zoneinfo-asia
cfg_y CONFIG_PACKAGE_iw

# 预编译 Rust 工具链（对齐上游「强制目标平台与机型」步骤）：
# PON 的 pon-omcid 与 openwrt-fttr 均含 Rust 代码，避免源码编译 LLVM 多耗时 ~114 分钟。
sed -i -E '/^#? ?CONFIG_(RUST_TOOLCHAINOPTS|RUST_TOOLCHAIN_NONE|RUST_TOOLCHAIN_BUILD|RUST_TOOLCHAIN_PREBUILT|RUST_TOOLCHAIN_HOST|USE_RUST_BUILD|USE_RUST_PREBUILT|USE_RUST_HOST|USE_RUST_TOOLCHAIN|KERNEL_RUST|BUILD_BINDGEN|USE_CBINDGEN|USE_CORROSION)[= ]/d' .config
cfg_y CONFIG_DEVEL
cfg_y CONFIG_CCACHE
cfg_del CONFIG_CCACHE_DIR
echo 'CONFIG_CCACHE_DIR=""' >> .config
echo "CONFIG_RUST_TOOLCHAINOPTS=y" >> .config
echo "# CONFIG_RUST_TOOLCHAIN_NONE is not set" >> .config
echo "# CONFIG_RUST_TOOLCHAIN_BUILD is not set" >> .config
echo "CONFIG_RUST_TOOLCHAIN_PREBUILT=y" >> .config
echo "# CONFIG_RUST_TOOLCHAIN_HOST is not set" >> .config
echo "CONFIG_USE_RUST_PREBUILT=y" >> .config
echo "CONFIG_USE_RUST_TOOLCHAIN=y" >> .config
echo "# CONFIG_KERNEL_RUST is not set" >> .config
echo "# CONFIG_BUILD_BINDGEN is not set" >> .config
echo "# CONFIG_USE_CBINDGEN is not set" >> .config
echo "# CONFIG_USE_CORROSION is not set" >> .config

# 宿主 rustup 添加 musl target（供包内 host cargo 调用，参考上游 build-env/action.yml；非致命）
if command -v rustup >/dev/null 2>&1; then
	rustup target add aarch64-unknown-linux-musl >/dev/null 2>&1 || true
fi

# OpenClash 与 dnsmasq 切换（与上游 apply-extra-packages.sh 一致；dnsmasq-full 向下兼容 +dnsmasq）
if [ "$OC_ON" = "true" ]; then
	cfg_y CONFIG_PACKAGE_luci-app-openclash
	cfg_y CONFIG_PACKAGE_dnsmasq-full
	cfg_n CONFIG_PACKAGE_dnsmasq
else
	cfg_n CONFIG_PACKAGE_luci-app-openclash
	cfg_n CONFIG_PACKAGE_dnsmasq-full
	cfg_y CONFIG_PACKAGE_dnsmasq
fi

# FTTR 开关与 TYFZA1 平台后端（tyfza1-fttr-olt 与 luci-app-fttr 菜单冲突，明确保持关闭）
if [ "$FTTR_ON" = "true" ]; then
	cfg_y CONFIG_FTTR_PLATFORM_TIANYI_TYFZA1
	cfg_y CONFIG_PACKAGE_openwrt-fttr
	cfg_y CONFIG_PACKAGE_luci-app-fttr
	cfg_y CONFIG_PACKAGE_kmod-tyfza1-cane-fpga
else
	cfg_n CONFIG_PACKAGE_openwrt-fttr
	cfg_n CONFIG_PACKAGE_luci-app-fttr
	cfg_n CONFIG_PACKAGE_kmod-tyfza1-cane-fpga
fi
cfg_n CONFIG_PACKAGE_tyfza1-fttr-olt
# 真正的互斥保护：qos-v1 与 qos-v2 不能同开
cfg_n CONFIG_PACKAGE_luci-app-rtl9617c-qos

# 时区默认值
CFG="./package/base-files/files/bin/config_generate"
if [ -f "$CFG" ]; then
	sed -i "s/option timezone.*/option timezone 'CST-8'/" "$CFG"
	sed -i "s/option zonename.*/option zonename 'Asia\/Shanghai'/" "$CFG"
fi

# uci-defaults：首启设置中文/主题/时区，并确保 Wi-Fi 默认开启且使用 WPA2 加密
mkdir -p files/etc/uci-defaults
cat > files/etc/uci-defaults/95-tyfza1-defaults <<EOF
#!/bin/sh
[ -f /etc/config/wireless ] || wifi config >/dev/null 2>&1 || true

uci -q batch <<UCI
set system.@system[0].zonename='Asia/Shanghai'
set system.@system[0].timezone='CST-8'
commit system
set luci.@core[0].lang='zh-cn'
set luci.@core[0].mediaurlbase='/luci-static/$WRT_THEME'
commit luci
set network.lan.ipaddr='$WRT_IP'
commit network
UCI

for dev in \$(uci -q show wireless | sed -n "s/^wireless\.\([^.=]*\)=wifi-device.*/\1/p"); do
	uci -q set wireless.\$dev.disabled='0'
	uci -q set wireless.\$dev.country='CN'
	uci -q set wireless.\$dev.channel='auto'
done

for iface in \$(uci -q show wireless | sed -n "s/^wireless\.\([^.=]*\)=wifi-iface.*/\1/p"); do
	uci -q set wireless.\$iface.ssid='$WRT_SSID'
	uci -q set wireless.\$iface.encryption='psk2'
	uci -q set wireless.\$iface.key='$WRT_WORD'
	uci -q set wireless.\$iface.disabled='0'
done
uci -q commit wireless

exit 0
EOF
chmod +x files/etc/uci-defaults/95-tyfza1-defaults

echo "TYFZA1 setup done: IP=$WRT_IP, theme=$WRT_THEME, fttr=$FTTR_ON, openclash=$OC_ON, rust_prebuilt=y"
