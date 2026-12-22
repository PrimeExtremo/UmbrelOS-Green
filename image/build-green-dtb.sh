#!/usr/bin/env bash
# Builds rk3566-ha-green.dtb: Linux 6.12.96 plus the Green board file from Home Assistant OS.
# Only the device tree is built; UmbrelOS keeps its own kernel.
#
# Usage: build-green-dtb.sh [output.dtb]
# Needs: curl git make flex bison bc, gcc and gcc-aarch64-linux-gnu. Downloads about 140 MB.
set -euo pipefail
OUT=$(realpath -m "${1:-rk3566-ha-green.dtb}")
KERNEL=linux-6.12.96
KERNEL_SHA256=7d2e1b5d5ab36b3a01856e71782dad2a54e634fb2b37c0a42998def3bbf957c1
HAOS_REV=00ade1a907f1bf405c7af819eccf46006b764f78
HAOS=https://raw.githubusercontent.com/home-assistant/operating-system/$HAOS_REV/buildroot-external/board/nabucasa/green/patches/linux
DTS=arch/arm64/boot/dts/rockchip/rk3566-ha-green.dts
mkdir -p "$(dirname "$OUT")"

# Outside any Git checkout, because `git apply` skips files that don't belong to the checkout.
W=$(mktemp -d); trap 'rm -rf "${W:?}"' EXIT
cd "$W"
curl -fsSL --retry 3 "https://cdn.kernel.org/pub/linux/kernel/v6.x/$KERNEL.tar.xz" -o linux.tar.xz
echo "$KERNEL_SHA256  linux.tar.xz" | sha256sum -c -
tar -xf linux.tar.xz
cd "$KERNEL"
# The board patches that touch the device tree, in order.
for p in 0001-arm64-dts-rockchip-Add-NabuCasa-Green-board \
         0003-arch-arm64-dts-green-Remove-spiflash-partitions \
         0005-green-emmc-use-HS200-mode \
         0006-arch-arm64-dts-green-Improve-LED-representation; do
  curl -fsSL --retry 3 "$HAOS/$p.patch" -o "$W/$p.patch"
  git apply --include="$DTS" "$W/$p.patch"
done
[ -f "$DTS" ] || { echo "the board patch did not create $DTS"; exit 1; }
export ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu-
make -s defconfig
make -s -j"$(nproc)" rockchip/rk3566-ha-green.dtb
install -m 644 arch/arm64/boot/dts/rockchip/rk3566-ha-green.dtb "$OUT"
sha256sum "$OUT"
