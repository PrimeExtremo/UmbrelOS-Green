#!/usr/bin/env bash
# Adds Home Assistant OS's Green eMMC fix to a NabuCasa/buildroot-installer checkout, so the
# U-Boot it builds can write to the eMMC. boot.cmd needs that to clear Rugix's one-try flag.
#
# buildroot-installer leaves DDR52 mode enabled. Home Assistant OS found that U-Boot's eMMC
# writes fail in that mode on the Green and switched to HS200:
#   https://github.com/home-assistant/operating-system/pull/3412
#   https://github.com/home-assistant/operating-system/pull/3511
# The patch applies to buildroot-installer's U-Boot (v2023.07.02) on top of its own patches.
# The result has NOT been booted on a Green yet.
#
# Usage: add-uboot-emmc-fix.sh <buildroot-installer checkout>   (then: make green_installer)
# If U-Boot was already built there, delete output/green_installer/build/uboot-* first.
set -euo pipefail
SRC=${1:?path to a NabuCasa/buildroot-installer checkout}
DIR=$SRC/buildroot-external/board/nabucasa/green/patches/uboot
REV=0452965fb04a86712fa1b6f58f9788abb1a8c937
NAME=0009-green-Do-not-use-eMMC-DDR52-mode-enable-HS200.patch
SHA256=7cc0c9a2b4e3a8246b5be633405afca676c76987c13b5dcf92c1c38371f823c3
[ -d "$DIR" ] || { echo "not a buildroot-installer checkout: $SRC"; exit 1; }
if grep -lq SPL_MMC_HS200_SUPPORT "$DIR"/*.patch; then echo "already has an HS200 patch, nothing to do"; exit 0; fi

tmp=$(mktemp); trap 'rm -f "$tmp"' EXIT
curl -fsSL "https://raw.githubusercontent.com/home-assistant/operating-system/$REV/buildroot-external/board/nabucasa/green/patches/uboot/$NAME" -o "$tmp"
echo "$SHA256  $tmp" | sha256sum -c - >/dev/null
install -m 644 "$tmp" "$DIR/0100-${NAME#*-}"
echo "added $DIR/0100-${NAME#*-}"
