#!/bin/bash
# Applies the UmbrelOS changes to the Nabu installer overlay and rebuilds.
# Usage: apply-overlay.sh <NabuCasa/buildroot-installer checkout>
set -e
S=$(realpath "${1:?path to a NabuCasa/buildroot-installer checkout}")
U=$(cd "$(dirname "$0")" && pwd)
LOG=$S/umbrel-installer-build.log
O=$S/buildroot-external/board/nabucasa/green/rootfs-overlay
install -m 0755 "$U/umbrel-flash" "$O/usr/bin/umbrel-flash"
install -m 0644 "$U/install-autostart.service" "$O/usr/lib/systemd/system/install-autostart.service"
sed -i 's/\r$//' "$O/usr/bin/umbrel-flash" "$O/usr/lib/systemd/system/install-autostart.service"
sed -i 's/^BR2_TARGET_GENERIC_HOSTNAME=.*/BR2_TARGET_GENERIC_HOSTNAME="green-umbrel-installer"/' "$S/buildroot-external/configs/green_installer_defconfig"
cd "$S"
git status --short
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
make green_installer > "$LOG" 2>&1 || { tail -30 "$LOG"; exit 1; }
tail -5 "$LOG"
T=$S/output/green_installer/target
ls -l "$T/usr/bin/umbrel-flash"
grep ExecStart "$T/usr/lib/systemd/system/install-autostart.service"
ls -l "$S/output/green_installer/images/boot.img.xz"
sha256sum "$S/output/green_installer/images/boot.img.xz"
