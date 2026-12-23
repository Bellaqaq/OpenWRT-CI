#!/bin/bash
# SPDX-License-Identifier: MIT

set -euo pipefail

OUTPUT_DIR=${1:-${GITHUB_WORKSPACE}/kmod-upload}
WORK_TMP=${RUNNER_TEMP:-/tmp}
CONFIG_BACKUP=${WORK_TMP}/firmware.config
STAGE_DIR=${WORK_TMP}/all-kmods

# The firmware image has already been built. Keep its configuration so the
# all-module build cannot change the firmware or the saved build configuration.
cp .config "$CONFIG_BACKUP"
restore_config() {
	cp "$CONFIG_BACKUP" .config
}
trap restore_config EXIT

sed -i '/^CONFIG_ALL_KMODS=/d; /^# CONFIG_ALL_KMODS is not set$/d' .config
printf '\nCONFIG_ALL_KMODS=y\n' >> .config
make defconfig -j"$(nproc)"

# Build every kernel module package selected by ALL_KMODS. This package target
# does not run the firmware image or rootfs installation targets.
make -j"$(nproc)" package/compile || make -j1 V=s package/compile

rm -rf "$STAGE_DIR" "$OUTPUT_DIR"
mkdir -p "$STAGE_DIR" "$OUTPUT_DIR"
find ./bin -type f \( -name '*.ipk' -o -name '*.apk' \) \
	\( -iname 'kmod-*' -o -iname 'kernel-*' -o -iname 'kernel_*' \) -print0 |
	sort -z | xargs -0 -r cp -ft "$STAGE_DIR"

PACKAGE_COUNT=$(find "$STAGE_DIR" -maxdepth 1 -type f | wc -l)
if [ "$PACKAGE_COUNT" -eq 0 ]; then
	echo "No kernel module packages were produced" >&2
	exit 1
fi

SAFE_BRANCH=${WRT_BRANCH//\//-}
ARCHIVE_NAME="kmods-${WRT_CONFIG}-${WRT_INFO}-${SAFE_BRANCH}-${WRT_DATE}.tar.gz"
tar -C "$STAGE_DIR" -czf "$OUTPUT_DIR/$ARCHIVE_NAME" .

restore_config
trap - EXIT
echo "Packaged $PACKAGE_COUNT kernel module files as $ARCHIVE_NAME"
