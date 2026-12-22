# Testing A/B updates and warm restart

None of this has run on hardware yet. Keep a serial console attached for every step: UART2, 1,500,000 baud, 8N1.

## 0. Before you start
- The SD and eMMC images are built from the same file, so their partitions may share PARTUUIDs. Linux could then mount the eMMC's root while booted from SD, and an update would write to the eMMC.
- Back up anything you want to keep from the Green first.
- The new U-Boot also changes the first boot stage. Read "Risk to know about" in [RESTART-AND-UPDATES.md](RESTART-AND-UPDATES.md) before writing it to the eMMC.
- Boot the image from microSD first to check that it starts. Don't install updates from there, because of the PARTUUID problem above. Test updates on the eMMC install.
- If you do test from SD, check this after boot and stop if root isn't on the SD card (mmcblk1) or if any PARTUUID appears twice:
  ```
  findmnt /
  lsblk -o NAME,PARTUUID
  ```

## 1. First boot
1. The console should print `Green: boot device mmc N` and `Green: booting boot partition 2, root partition 4`.
2. On the first boot, Rugix creates the boot-b, system-b and data partitions. That's expected.
3. `rugix-ctrl system info` should report boot flow `grub` and active group `a`.

## 2. Check that U-Boot and Rugix have what this needs
In U-Boot (press a key during the 3-second delay):
```
fatwrite             # must print usage, not "Unknown command"
ext4ls mmc 0:2 /     # use the N printed above; must list vmlinuz and initrd.img
```
If `fatwrite` is missing or fails, the spare slot is never tried, so updates install but never switch. The option is `CONFIG_FAT_WRITE` (on by default with EFI support). Write errors point to the eMMC mode: check that `image/add-uboot-emmc-fix.sh` ran before U-Boot was built. `mmc dev 0; mmc info` should report HS200.

On Linux: `/usr/bin/rugix-ctrl update install --help` must list `--bundle-hash` and `--reboot`. If either is missing, adjust `device/green-update`.

## 3. The guard
Click Update in the Umbrel UI. It must fail with "This Home Assistant Green port cannot use the official update". Without the guard, the stock script would install Umbrel's **amd64** bundle, because the Green reports the `grub` boot flow.

## 4. Update
1. Run `sudo green-update <tag>`, using a release built with `umbrel-patch/build-green-bundle.sh`.
2. After the reboot, the console should print `boot partition 3, root partition 5`.
3. `rugix-ctrl system info` should show group `b`, and the UI should show the new version.
4. Unplug the power, plug it back in, and check the Green comes back on B. That confirms the update was committed.

## 5. Rollback
Install an update with `rugix-ctrl update install --reboot no …`. Reboot, then cut power while the new slot is booting, before it's committed. The next boot must come back on the old slot.

## 6. Warm restart (not fixed yet)
Background: [RESTART-AND-UPDATES.md](RESTART-AND-UPDATES.md).

1. Run `reboot` and capture the whole console log.
2. Note where it stops:
   - **no output after the reset:** the reset path. Suspects are the PSCI/TF-A reset and PMIC state.
   - **it stops in U-Boot:** the eMMC or SD card is still in a high-speed or 1.8 V mode.
   - **Linux boots but the box is unreachable:** log in on the console, then check `ip link` and `dmesg | grep -iE 'eth|stmmac|phy'`.
3. Updates also reboot warm. If an update test hangs, write down which of these stages it stopped at before blaming `boot.cmd`.

Only call updates "working" in the README and on the site after steps 3 to 5 pass.
