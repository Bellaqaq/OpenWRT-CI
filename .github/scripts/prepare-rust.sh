#!/bin/bash
# SPDX-License-Identifier: MIT
# Copyright (C) 2026 VIKINGYFY

set -euo pipefail

REPORT_DIR="${GITHUB_WORKSPACE:-$PWD}/build-reports"
mkdir -p "$REPORT_DIR"

test -f "$PWD/include/rust-values.mk"

# Rust is now part of the OpenWrt core. Read its pinned version and target
# mapping from the same file used by the build system.
IFS='|' read -r RUST_VERSION RUST_TARGET < <(
	make --no-print-directory -s -f - TOPDIR="$PWD" ci-rust-info <<'MAKE'
include $(TOPDIR)/rules.mk
include $(INCLUDE_DIR)/rust-values.mk
.PHONY: ci-rust-info
ci-rust-info:
	@printf '%s|%s\n' '$(RUST_VERSION)' '$(RUSTC_TARGET_ARCH)'
MAKE
)
test -n "$RUST_VERSION"
test -n "$RUST_TARGET"

RUSTUP_BIN=$(command -v rustup || true)
if [ -z "$RUSTUP_BIN" ]; then
	for candidate in "$HOME/.cargo/bin/rustup" /usr/bin/rustup; do
		if [ -x "$candidate" ]; then RUSTUP_BIN=$candidate; break; fi
	done
fi
if [ -z "$RUSTUP_BIN" ]; then
	echo "rustup is missing from the GitHub runner" >&2
	exit 1
fi
PATH="$(dirname "$RUSTUP_BIN"):$PATH"
export PATH

find_toolchain() {
	rustup toolchain list | awk -v version="$RUST_VERSION" '
		$1 == version || index($1, version "-") == 1 { print $1; exit }
	'
}

rustc_version() {
	rustup run "$1" rustc --version 2>/dev/null | awk '{ print $2 }' || true
}

RUST_TOOLCHAIN=$(rustup show active-toolchain 2>/dev/null | awk '{ print $1 }' || true)
if [ -z "$RUST_TOOLCHAIN" ] || [ "$(rustc_version "$RUST_TOOLCHAIN")" != "$RUST_VERSION" ]; then
	RUST_TOOLCHAIN=$(find_toolchain)
fi
if [ -z "$RUST_TOOLCHAIN" ]; then
	rustup toolchain install "$RUST_VERSION" --profile minimal --no-self-update
	RUST_TOOLCHAIN=$(find_toolchain)
fi
test -n "$RUST_TOOLCHAIN"
rustup default "$RUST_TOOLCHAIN" >/dev/null
rustup target add --toolchain "$RUST_TOOLCHAIN" "$RUST_TARGET"

RUST_ROOT=$(rustup run "$RUST_TOOLCHAIN" rustc --print sysroot)
test -d "$RUST_ROOT/lib/rustlib/$RUST_TARGET/lib"
for tool in cargo rustc; do
	test -x "$RUST_ROOT/bin/$tool"
done

# tools/rust supplies the normal OpenWrt host-build integration in host mode.
sed -i -E '/^(# )?CONFIG_(RUST_TOOLCHAINOPTS|RUST_TOOLCHAIN_(NONE|BUILD|PREBUILT|HOST|HOST_PATH)|USE_RUST_(BUILD|PREBUILT|HOST|TOOLCHAIN))(=| is not set$)/d' .config
{
	echo 'CONFIG_RUST_TOOLCHAINOPTS=y'
	echo 'CONFIG_RUST_TOOLCHAIN_HOST=y'
	printf 'CONFIG_RUST_TOOLCHAIN_HOST_PATH="%s"\n' "$RUST_ROOT"
} >> .config
make defconfig -j"$(nproc)"
grep -Fxq 'CONFIG_USE_RUST_HOST=y' .config
grep -Fxq 'CONFIG_USE_RUST_TOOLCHAIN=y' .config

{
	printf 'Rust toolchain: %s\n' "$RUST_TOOLCHAIN"
	printf 'Rust target: %s\n' "$RUST_TARGET"
	"$RUST_ROOT/bin/rustc" --version
	echo "Using runner Rust $RUST_TOOLCHAIN for $RUST_TARGET"
} | tee "$REPORT_DIR/rust-toolchain.txt"
