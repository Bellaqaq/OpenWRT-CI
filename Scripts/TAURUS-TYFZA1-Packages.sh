#!/bin/bash
# SPDX-License-Identifier: MIT
# TYFZA1 专用拉包脚本（在 ./wrt 源码根目录执行；WRT-CORE 已先跑过 feeds update/install）
# 参考上游 crysister diy-part1.sh 与 Update/Install feeds 步骤对齐：
#   1) 修复 image/Makefile 可能的 conntrack-tools 拼写问题（仅存在时替换）
#   2) 拉齐 rtl9617c feed 的 git 子模块并强制重装该 feed 与 rtl9617c_toys 索引
#   3) 按 WRT_HOOK_ARGS（形如 fttr=true,openclash=true）拉取第三方习惯插件与 FTTR 包

set -euo pipefail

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

# 上游 diy-part1.sh 的 image/Makefile 拼写防护（存在才改）
IMG_MK="target/linux/taurus/image/Makefile"
if [ -f "$IMG_MK" ] && grep -qw 'conntrack-tools' "$IMG_MK"; then
	sed -i 's/\bconntrack-tools\b/conntrack/g' "$IMG_MK"
	echo "Fixed conntrack-tools -> conntrack in $IMG_MK"
fi

# 确保 rtl9617c feed 的 10 个 submodule 全部拉齐（部分 feeds 脚本不自动递归 submodule）
if [ -f feeds/rtl9617c/.gitmodules ]; then
	echo "Syncing rtl9617c feed git submodules..."
	(cd feeds/rtl9617c && git submodule update --init --recursive --depth=1) || \
	(cd feeds/rtl9617c && git submodule update --init --recursive)
	./scripts/feeds update -i
	./scripts/feeds install -a -f -p rtl9617c
fi
if [ -d feeds/rtl9617c_toys ]; then
	./scripts/feeds install -a -f -p rtl9617c_toys
fi

CUSTOM_DIR="package/custom-tyfza1"
mkdir -p "$CUSTOM_DIR"

clone_repo() {
	local repo=$1 branch=$2 dest=$3
	local i
	for i in 1 2 3; do
		if git clone --depth=1 --single-branch --branch "$branch" "https://github.com/$repo.git" "$dest"; then
			return 0
		fi
		echo "clone $repo ($branch) failed, retry $i/3..." >&2
		sleep 5
	done
	return 1
}

install_dir_pkg() {
	local src=$1 dest_rel=$2
	[ -f "$src/Makefile" ] || { echo "ERROR: $src/Makefile not found" >&2; exit 1; }
	local base=${dest_rel##*/} link
	# 移除 package/feeds 下同名软链接，避免同名包重复索引
	for link in ./package/feeds/*/"$base"; do
		if [ -L "$link" ] || [ -e "$link" ]; then
			rm -f -- "$link" || true
		fi
	done
	rm -rf "$dest_rel"
	mkdir -p "$(dirname "$dest_rel")"
	cp -a "$src" "$dest_rel"
	echo "Installed custom package: $dest_rel"
}

TMP_ROOT=$(mktemp -d)
trap 'rm -rf "$TMP_ROOT"' EXIT

# 1. 主题：vantage（当前主力）+ argon（备选，含配置面板）
clone_repo "anothaDev/luci-theme-vantage" "main" "$TMP_ROOT/vantage"
install_dir_pkg "$TMP_ROOT/vantage/luci-theme-vantage" "$CUSTOM_DIR/luci-theme-vantage"
install_dir_pkg "$TMP_ROOT/vantage/luci-app-vantage" "$CUSTOM_DIR/luci-app-vantage"

clone_repo "sbwml/luci-theme-argon" "openwrt-25.12" "$TMP_ROOT/argon"
install_dir_pkg "$TMP_ROOT/argon/luci-theme-argon" "$CUSTOM_DIR/luci-theme-argon"
install_dir_pkg "$TMP_ROOT/argon/luci-app-argon-config" "$CUSTOM_DIR/luci-app-argon-config"
ARGON_CFG="$CUSTOM_DIR/luci-app-argon-config/root/etc/config/argon"
if [ -f "$ARGON_CFG" ]; then
	sed -i "s/primary '.*'/primary '#31a1a1'/g; s/'0.2'/'0.5'/g; s/'none'/'bing'/g; s/'600'/'normal'/g" "$ARGON_CFG"
fi

# 2. OpenClash（可选开关；核心默认不内置，可在 PACKAGE 加 CONFIG_LUCI_APP_OPENCLASH_INCLUDE_CORE=y）
if [ "$OC_ON" = "true" ]; then
	clone_repo "vernesong/OpenClash" "master" "$TMP_ROOT/openclash"
	install_dir_pkg "$TMP_ROOT/openclash/luci-app-openclash" "$CUSTOM_DIR/luci-app-openclash"
else
	echo "OpenClash disabled by OPENCLASH=$OC_ON"
fi

# 3. OxiDNS LuCI、natmapt + LuCI、wolultra、diskmanager（你的 GENERAL.txt 习惯）
clone_repo "svenshi/luci-app-oxidns" "main" "$TMP_ROOT/oxidns"
install_dir_pkg "$TMP_ROOT/oxidns" "$CUSTOM_DIR/luci-app-oxidns"

clone_repo "muink/openwrt-natmapt" "master" "$TMP_ROOT/natmapt"
install_dir_pkg "$TMP_ROOT/natmapt" "$CUSTOM_DIR/natmapt"
clone_repo "muink/luci-app-natmapt" "master" "$TMP_ROOT/natmapt_luci"
install_dir_pkg "$TMP_ROOT/natmapt_luci" "$CUSTOM_DIR/luci-app-natmapt"
NATMAPT_MENU="$CUSTOM_DIR/luci-app-natmapt/root/usr/share/luci/menu.d/luci-app-natmap.json"
if [ -f "$NATMAPT_MENU" ]; then
	sed -i "s/network/services/g" "$NATMAPT_MENU"
fi

clone_repo "VIKINGYFY/packages" "main" "$TMP_ROOT/viking"
install_dir_pkg "$TMP_ROOT/viking/luci-app-wolultra" "$CUSTOM_DIR/luci-app-wolultra"
install_dir_pkg "$TMP_ROOT/viking/luci-app-diskmanager" "$CUSTOM_DIR/luci-app-diskmanager"

# 4. FTTR（openwrt-fttr 与 tyfza1-cane-fpga 在 feed 子模块内是二级目录，按上游 diy-part1.sh 方式显式安装）
#    luci-app-fttr 由已强装索引的 feeds/rtl9617c/luci-app-fttr 子模块提供。
if [ "$FTTR_ON" = "true" ]; then
	clone_repo "crysister/openwrt-fttr" "main" "$TMP_ROOT/openwrt-fttr"
	install_dir_pkg "$TMP_ROOT/openwrt-fttr/fttr" "$CUSTOM_DIR/openwrt-fttr"
	install_dir_pkg "$TMP_ROOT/openwrt-fttr/tyfza1-cane-fpga" "$CUSTOM_DIR/tyfza1-cane-fpga"
	if [ ! -f "feeds/rtl9617c/luci-app-fttr/Makefile" ] && [ ! -f "package/feeds/rtl9617c/luci-app-fttr/Makefile" ]; then
		echo "ERROR: feeds/rtl9617c 未找到 luci-app-fttr/Makefile" >&2
		exit 1
	fi
	echo "FTTR packages prepared (openwrt-fttr + tyfza1-cane-fpga + feed luci-app-fttr)."
fi

echo "TAURUS-TYFZA1 custom packages installed successfully. (fttr=$FTTR_ON openclash=$OC_ON)"
