#!/bin/bash
# SPDX-License-Identifier: MIT
# TYFZA1 defconfig 后硬校验（在 ./wrt 内运行，时机：make defconfig 之后、make clean 之前）
# 思路对齐上游 .github/required-packages.txt 的「校验关键包」：
#   - 正向：本配置明确要的包与平台/机型锁定项必须全部 =y，防止 defconfig 因依赖不满足静默剔除
#   - 反向：只拦真实冲突（qos-v1 撞 qos-v2、tyfza1-fttr-olt 撞 luci-app-fttr、choice 冲突导致丢设备）
#   - 上游清单里的其他 `!` 项属于预设可选偏好，本构建不做强制禁止

set -euo pipefail

WRT_CONFIG=${WRT_CONFIG:-TAURUS-TYFZA1-2P5G-WIFI-YES}
WRT_HOOK_ARGS=${WRT_HOOK_ARGS:-fttr=true,openclash=true}
PROFILE="tianyi_tyfza1_2p5g"
CFG_FILE="$GITHUB_WORKSPACE/Config/${WRT_CONFIG}.txt"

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
# 与 Setup.sh 保持一致的布尔归一化，非 true/false 回退为 true
[ "$FTTR_ON" = "false" ] || FTTR_ON=true
[ "$OC_ON" = "false" ] || OC_ON=true
echo "::notice::TYFZA1 Verify 生效开关: fttr=$FTTR_ON, openclash=$OC_ON (WRT_HOOK_ARGS=$WRT_HOOK_ARGS)"

FAIL=0
err() { echo "::error::$*" >&2; FAIL=1; }

# 1. 目标平台与单机型选择校验（上游官方规则）
for sym in \
	CONFIG_TARGET_taurus \
	CONFIG_TARGET_taurus_generic \
	CONFIG_TARGET_MULTI_PROFILE \
	CONFIG_TARGET_PER_DEVICE_ROOTFS \
	"CONFIG_TARGET_DEVICE_taurus_generic_DEVICE_${PROFILE}" \
	CONFIG_TARGET_ROOTFS_INITRAMFS \
	CONFIG_CCACHE \
	CONFIG_RUST_TOOLCHAIN_HOST \
	CONFIG_USE_RUST_HOST \
	CONFIG_USE_RUST_TOOLCHAIN
do
	if ! grep -q "^${sym}=y$" .config; then
		err "defconfig 后缺少或失效: ${sym}=y"
	fi
done

if grep -q '^CONFIG_RUST_TOOLCHAIN_PREBUILT=y$' .config; then
	err "RUST_TOOLCHAIN_PREBUILT 仍被选中（缺少目标 musl std 会导致 pon-control 报 E0463）"
fi

HOST_SYSROOT=$(sed -n 's/^CONFIG_RUST_TOOLCHAIN_HOST_PATH="\([^"]*\)"$/\1/p' .config | tail -1)
if [ -z "$HOST_SYSROOT" ] || [ ! -x "$HOST_SYSROOT/bin/rustc" ] || [ ! -d "$HOST_SYSROOT/lib/rustlib/aarch64-unknown-linux-musl/lib" ]; then
	err "CONFIG_RUST_TOOLCHAIN_HOST_PATH 无效或缺目标 std: ${HOST_SYSROOT:-<empty>}"
fi

# 反向校验：只允许 tianyi_tyfza1_2p5g 一台设备被勾选
EXTRA_DEV=$(grep -oE "^CONFIG_TARGET_DEVICE_taurus_generic_DEVICE_[A-Za-z0-9_.-]+=y" .config \
	| sed 's/^CONFIG_TARGET_DEVICE_taurus_generic_DEVICE_//; s/=y$//' | grep -vx "$PROFILE" || true)
if [ -n "$EXTRA_DEV" ]; then
	err "除 ${PROFILE} 外还额外勾选了其他机型（会被一起编出）: $EXTRA_DEV"
fi

if grep -q '^CONFIG_USE_LLVM_BUILD=y$' .config; then
	err "CONFIG_USE_LLVM_BUILD=y 被意外拉起，会触发长时间 LLVM 源码编译"
fi

# 2. 本配置文件里所有 CONFIG_PACKAGE_*=y 必须在 defconfig 后存活
#    注：OpenClash / FTTR 相关由 Setup 根据开关二次写入，下面单独核对
MISS=""
while IFS= read -r line; do
	case "$line" in
		CONFIG_PACKAGE_luci-app-openclash=*) continue ;;
		CONFIG_PACKAGE_openwrt-fttr=*|CONFIG_PACKAGE_luci-app-fttr=*|CONFIG_PACKAGE_kmod-tyfza1-cane-fpga=*) continue ;;
	esac
	pkg=${line#CONFIG_PACKAGE_}
	pkg=${pkg%=y}
	if ! grep -q "^CONFIG_PACKAGE_${pkg}=y$" .config; then
		MISS="$MISS $pkg"
	fi
done < <(grep -E '^CONFIG_PACKAGE_[A-Za-z0-9_+.-]+=y$' "$CFG_FILE" || true)

# IPTV v2 四个可选后端依赖包本体也须存活（immortalwrt/packages 均提供，Makefile 默认全开）
for pkg in luci-app-rtl9617c-iptv-v2 rtp2httpd msd_lite udpxy omcproxy; do
	grep -q "^CONFIG_PACKAGE_${pkg}=y$" .config || MISS="$MISS $pkg"
done

# 开关控制的包单独核验
if [ "$OC_ON" = "true" ]; then
	for pkg in luci-app-openclash dnsmasq-full; do
		grep -q "^CONFIG_PACKAGE_${pkg}=y$" .config || MISS="$MISS $pkg"
	done
	if grep -q '^CONFIG_PACKAGE_dnsmasq=y$' .config; then
		err "OpenClash 模式下普通 dnsmasq 仍为 =y（应为 dnsmasq-full 替代）"
	fi
fi
if [ "$FTTR_ON" = "true" ]; then
	for pkg in openwrt-fttr luci-app-fttr kmod-tyfza1-cane-fpga; do
		grep -q "^CONFIG_PACKAGE_${pkg}=y$" .config || MISS="$MISS $pkg"
	done
	if ! grep -q '^CONFIG_FTTR_PLATFORM_TIANYI_TYFZA1=y$' .config; then
		err "FTTR 开启但 CONFIG_FTTR_PLATFORM_TIANYI_TYFZA1 未生效"
	fi
fi

# 3. 真正的互斥/撞车包校验
for bad in luci-app-rtl9617c-qos tyfza1-fttr-olt; do
	if grep -q "^CONFIG_PACKAGE_${bad}=y$" .config; then
		err "互斥包 ${bad} 被意外启用"
	fi
done

mkdir -p build-reports
if [ "$FAIL" -ne 0 ] || [ -n "$MISS" ]; then
	{
		echo "TYFZA1 defconfig verification FAILED"
		[ -n "$MISS" ] && echo "Missing packages after defconfig:$MISS"
	} | tee -a build-reports/tyfza1-verify-failed.txt
	[ -n "$MISS" ] && echo "::error::defconfig 之后以下必需包未生效（依赖缺失/包名变动/互斥被剔除）:$MISS"
	exit 1
fi

echo "✅ TYFZA1 defconfig 硬校验全部通过（机型 ${PROFILE}，PON/PE/QoS-v2/FXS/IPTV/FTTR=${FTTR_ON}/OpenClash=${OC_ON}）"
