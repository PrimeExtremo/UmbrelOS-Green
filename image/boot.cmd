# A/B boot script for UmbrelOS on the Home Assistant Green (Nabu Casa U-Boot).
#
# rugix-ctrl (UmbrelOS's updater) keeps using its GRUB boot flow and writes two files on the
# FAT config partition. This script reads them the way Rugix's GRUB config does:
#   rugpi/primary.grubenv    rugpi_bootpart=2|3   committed slot (2 = A, 3 = B)
#   rugpi/boot_spare.grubenv rugpi_boot_spare=true|false   try the other slot once
# The spare flag is cleared before booting the spare slot. If the new slot fails to boot or is
# never committed, the next boot returns to the committed slot (automatic rollback).
#
# Needs a U-Boot that can write to the eMMC: see image/add-uboot-emmc-fix.sh. If fatwrite fails,
# the script stays on the committed slot and the update never takes effect.
#
# Compile: mkimage -A arm64 -T script -C none -d boot.cmd boot.scr

setenv cfgpart ${distro_bootpart}
if test -z "${cfgpart}"; then setenv cfgpart 1; fi
# Scratch buffer for env files; the kernel is loaded here later, after they are parsed.
setenv envaddr ${kernel_addr_r}
echo "Green: boot device ${devtype} ${devnum}"

# GRUB env blocks are plain text; lines starting with '#' (header and padding) are skipped.
# Only the named variable is imported, so a damaged file can't change anything else. The
# secondary copy is used whenever the primary doesn't give a valid slot, not just when missing.
setenv rugpi_bootpart
if load ${devtype} ${devnum}:${cfgpart} ${envaddr} rugpi/primary.grubenv; then
  env import -t ${envaddr} ${filesize} rugpi_bootpart
fi
if test "${rugpi_bootpart}" != "2" && test "${rugpi_bootpart}" != "3"; then
  echo "Green: primary.grubenv is missing or damaged, trying secondary.grubenv"
  setenv rugpi_bootpart
  if load ${devtype} ${devnum}:${cfgpart} ${envaddr} rugpi/secondary.grubenv; then
    env import -t ${envaddr} ${filesize} rugpi_bootpart
  fi
fi
if test "${rugpi_bootpart}" != "2" && test "${rugpi_bootpart}" != "3"; then
  echo "Green: no valid committed slot found, using A"
  setenv rugpi_bootpart 2
fi

setenv rugpi_boot_spare false
if load ${devtype} ${devnum}:${cfgpart} ${envaddr} rugpi/boot_spare.grubenv; then
  env import -t ${envaddr} ${filesize} rugpi_boot_spare
fi

setenv trying_spare false
setenv bootpart ${rugpi_bootpart}
if test "${rugpi_boot_spare}" = "true"; then
  # One try only: write the prebuilt "false" block back before booting the spare slot.
  if load ${devtype} ${devnum}:${cfgpart} ${envaddr} green/boot_spare.false; then
    if fatwrite ${devtype} ${devnum}:${cfgpart} ${envaddr} rugpi/boot_spare.grubenv ${filesize}; then
      setenv trying_spare true
      if test "${rugpi_bootpart}" = "2"; then setenv bootpart 3; else setenv bootpart 2; fi
    else
      echo "Green: cannot clear the spare flag; staying on the committed slot"
    fi
  fi
fi

# Boot partitions 2/3 hold kernel + initrd; system partitions are 4 (A) and 5 (B).
if test "${bootpart}" = "2"; then setenv syspart 4; else setenv syspart 5; fi
part uuid ${devtype} ${devnum}:${syspart} rootuuid
echo "Green: booting boot partition ${bootpart}, root partition ${syspart} (${rootuuid})"

setenv bootargs "console=ttyS2,1500000n8 console=tty0 loglevel=3 panic=5 module_blacklist=esp4,esp6,rxrpc initcall_blacklist=esp4_init,esp6_init,af_rxrpc_init gpt ro init=/usr/bin/rugix-ctrl root=PARTUUID=${rootuuid}"

if load ${devtype} ${devnum}:${cfgpart} ${fdt_addr_r} rockchip/rk3566-ha-green.dtb && load ${devtype} ${devnum}:${bootpart} ${kernel_addr_r} vmlinuz && load ${devtype} ${devnum}:${bootpart} ${ramdisk_addr_r} initrd.img; then
  setenv initrd_size ${filesize}
  booti ${kernel_addr_r} ${ramdisk_addr_r}:${initrd_size} ${fdt_addr_r}
fi

# Only reached if a file is missing or booti refuses the kernel.
if test "${trying_spare}" = "true"; then
  # The spare flag is already cleared, so a reset goes back to the committed slot.
  echo "Green: spare slot failed, resetting to the committed slot"
  sleep 5
  reset
fi
# A reset would only repeat this forever. Ending the script lets U-Boot try the next device.
echo "Green: committed slot failed, returning to U-Boot"
