# Restart and update problems: what is known

Status on 22 December 2026. Findings come from reading source code, plus a QEMU test of the boot script. Nothing here has been confirmed on a Green with a serial console yet.

Sources: Umbrel 2.0.0 (`9298257b`) and 2.1.1 (`c5b9bff`), Rugix v1.2.1-dev.1 and v1.3.2 (the versions those releases pin), [NabuCasa/buildroot-installer](https://github.com/NabuCasa/buildroot-installer), [home-assistant/operating-system](https://github.com/home-assistant/operating-system), Linux 6.12 and U-Boot v2023.07.02.

## Over-the-air updates

### Evidence

- **Updates can't take effect on the October build.** Its `extlinux.conf` always boots the kernel copied to the FAT partition, with slot A as root. Rugix writes an update to the spare slot and sets `rugpi/boot_spare.grubenv`. Only GRUB reads that file, and GRUB never runs here.
- **An official update would not replace the boot files.** The README used to say it might. Rugix's GRUB flow writes only `rugpi/*.grubenv` on the FAT partition and `boot.grubenv` in the spare slot. Umbrel's bundle holds the boot and system slots. U-Boot, `extlinux.conf`, the device tree and the FAT copy of the kernel are not touched.
- **The Update button would install the wrong architecture.** Umbrel's 2.1.1 update script picks a bundle from the Rugix boot flow. The Green reports `grub`, which the script maps to `umbrelos-amd64.update`. On the October build that fills slot B with amd64 files, restarts, and comes back on 2.0.0 (if the restart works).
- **The first draft of `green-update` could not have worked.** It passed `--verify-bundle`. The option is `--bundle-hash` in both Rugix versions.
- **The installer's U-Boot probably can't clear the one-try flag.** `boot.cmd` must write to the eMMC before it tries the spare slot. Home Assistant OS found that U-Boot's eMMC writes [fail on the Green](https://github.com/home-assistant/operating-system/pull/3412) in DDR52 mode, and disabled that mode. The buildroot-installer patches still enable it. The missing patch applies cleanly there; `image/add-uboot-emmc-fix.sh` adds it.
- **A spare slot with missing files would have hung.** `boot.cmd` stopped at `boot failed`. It now resets, which returns to the committed slot. If the committed slot itself fails, the script hands control back to U-Boot, which tries the next device.
- **The slot logic works in QEMU.** `tests/test-boot-script.sh` builds a stand-in image with `build-green-image.sh` and boots it: committed A and B, one try of the spare slot, rollback, missing or damaged env files, a flag that can't be cleared, and slots without a kernel.
- **2.1.1 keeps what `boot.cmd` relies on:** the same partition order and the same env files. The Green patch still applies to it.

### Hypotheses

- With the eMMC fix, `fatwrite` works on the Green. Home Assistant OS's result suggests so, but it used U-Boot 2024.01, not v2023.07.02.
- The Umbrel 2.1.1 kernel boots with the device tree from this port.

### Risk to know about

The eMMC fix also changes SPL, the first loader stage. The README says the Green boots microSD before eMMC. That order is set in SPL (`u-boot,spl-boot-order`), and I believe the RK3566 boot ROM itself looks for SPL on the eMMC before the SD card. If so, a broken SPL on the eMMC could also block the microSD route. Boot a new U-Boot from microSD first, and find out how to force the Green into recovery before writing it to the eMMC.

## Restart leaves the box unreachable

The cause is not known. A serial log is needed.

### Evidence

- Umbrel's Restart runs plain `reboot`.
- On this board the kernel resets through the RK809 power chip (`rk808_restart`, priority 192) before the PSCI firmware reset (priority 129). Home Assistant OS uses the same device tree and the same kernel driver, so that path is not special to this port.
- The October build boots with `panic=0`: after a kernel panic Linux waits forever. Umbrel's own command line uses `panic=5`, which restarts after 5 seconds. So any panic on this build looks exactly like "unreachable until the power is pulled". New builds use `panic=5`.
- This port differs from Home Assistant OS in its U-Boot (v2023.07.02 with DDR52, against 2026.04 with HS200) and its kernel (Debian's generic one, with the eMMC driver as a module).

### Hypotheses, most likely first

1. **The eMMC is in a bad state after a warm restart.** Linux leaves it in HS200 mode, and only pulling the power is sure to reset it. The next boot then fails in SPL, in U-Boot, or in Linux while looking for the root partition. The last case ends in a panic, and `panic=0` makes it permanent. The U-Boot fix may help.
2. **The reset never completes** and the board stays halted.
3. **Linux starts, but Ethernet doesn't come up.**

`panic=5` is not a fix. It only turns a permanent stop into another attempt.

### Telling them apart without a serial console

After a failed Restart, wait 5 minutes, then pull the power. When the Green is back, log in over SSH:

```
sudo journalctl --list-boots
```

- **An extra boot between the Restart and the power pull:** Linux did start, so it's hypothesis 3. Read it with `sudo journalctl -b -1`.
- **No extra boot:** Linux stopped before it could write logs, or never started. That leaves 1 or 2, and needs the serial console (see [TESTING-UPDATES.md](TESTING-UPDATES.md)).

This only works if the journal survives a restart. Check that `--list-boots` shows more than one boot before relying on it.
