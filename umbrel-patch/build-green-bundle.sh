#!/usr/bin/env bash
# Builds, from one Umbrel release tag, both Green artifacts:
#   umbrelos-green-base.img       input for image/build-green-image.sh
#   umbrelos-green.update(.hash)  update bundle, to publish as a GitHub release of this repo
#
# Usage: build-green-bundle.sh <umbrel-tag> <umbrel-checkout> <u-boot-rockchip.bin> <rk3566-ha-green.dtb>
#
# Not yet run end to end. Re-check before every release (the Green's updates rely on these):
#  - packages/os/rugix: the arm64 layout (boot-a/b = partitions 2/3, system-a/b = 4/5) and the
#    GRUB boot flow files (rugpi/primary.grubenv, rugpi/boot_spare.grubenv) still match boot.cmd.
#  - umbrel-green-experimental.patch still applies.
set -euo pipefail
TAG=${1:?umbrel tag, e.g. 2.1.1}; SRC=$(realpath "${2:?path to a getumbrel/umbrel checkout}")
UBOOT=$(realpath "${3:?u-boot-rockchip.bin}"); DTB=$(realpath "${4:?rk3566-ha-green.dtb}")
HERE=$(cd "$(dirname "$0")" && pwd)
command -v mkimage >/dev/null || { echo "mkimage is missing (u-boot-tools)"; exit 1; }
[ -z "$(git -C "$SRC" status --porcelain)" ] || { echo "$SRC has local changes; use a clean checkout"; exit 1; }

git -C "$SRC" fetch --tags
git -C "$SRC" checkout --detach "refs/tags/$TAG"
git -C "$SRC" apply --check "$HERE/umbrel-green-experimental.patch"
git -C "$SRC" apply "$HERE/umbrel-green-experimental.patch"
FILES=$SRC/packages/os/rugix/recipes/setup-green/files
cp "$HERE/../device/rugix-ctrl-guard" "$HERE/../device/green-update" "$FILES/"
# The setup-green recipe installs these three and fails without them.
cp "$UBOOT" "$FILES/u-boot-rockchip.bin"
cp "$DTB" "$FILES/rk3566-ha-green.dtb"
mkimage -A arm64 -T script -C none -d "$HERE/../image/boot.cmd" "$FILES/boot.scr" >/dev/null

cd "$SRC/packages/os"
# Build only the arm64 root filesystem with Umbrel's own script, then stage it the way
# build.sh's build_rugix_artifacts does and bake the Green system instead of generic arm64.
# Without SKIP_OS_BUILD_CLEANUP, build.sh deletes the root filesystem when it exits.
SKIP_PI=1 SKIP_AMD64=1 SKIP_RUGIX_ARTIFACTS=1 SKIP_OS_BUILD_CLEANUP=true ./build.sh "$TAG"
mkdir -p rugix/build/umbrelos-root
cp build/umbrelos-root-arm64.tar rugix/build/umbrelos-root/
cp overlay/etc/{hostname,hosts} rugix/recipes/fix-overlay/files
# Same pinned Rugix Bakery as build.sh, rather than run-bakery's floating default.
RUGIX_BAKERY_IMAGE=$(sed -n 's/^export RUGIX_BAKERY_IMAGE="\([^"]*\)".*/\1/p' build.sh)
[ -n "$RUGIX_BAKERY_IMAGE" ] || { echo "no pinned Rugix Bakery image found in build.sh"; exit 1; }
export RUGIX_BAKERY_IMAGE
cd rugix
./run-bakery bake bundle --release-version "$TAG" umbrelos-green
out="$SRC/packages/os/build"
# run-bakery only mounts this directory into its container, so hash before moving.
./run-bakery bundler hash build/umbrelos-green/system.rugixb > "$out/umbrelos-green.update.hash"
mv -f build/umbrelos-green/system.rugixb "$out/umbrelos-green.update"
mv -f build/umbrelos-green/system.img "$out/umbrelos-green-base.img"
echo "Image: $out/umbrelos-green-base.img"
echo "Publish $out/umbrelos-green.update and .hash as release $TAG of PrimeExtremo/UmbrelOS-Green."
