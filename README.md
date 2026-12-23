# UmbrelOS on the Home Assistant Green

[![test](https://github.com/PrimeExtremo/UmbrelOS-Green/actions/workflows/test.yml/badge.svg)](https://github.com/PrimeExtremo/UmbrelOS-Green/actions/workflows/test.yml)

Scripts and notes for running **UmbrelOS 2.0**, a home server system, on a **Home Assistant Green**, a small home automation box (Rockchip RK3566, 4 GB RAM, 32 GB internal storage). It installs on the internal storage, so no SD card is needed afterwards.

**This is an unofficial, experimental project.** It is not made or supported by Umbrel, Nabu Casa or Home Assistant. Use it at your own risk. There is nothing ready to download: you build the image yourself.

> **Installing erases Home Assistant from the Green.** Make a Home Assistant backup first if you want to keep your setup.
> The Green can always be returned to Home Assistant with Nabu Casa's official microSD installer. The Green boots from microSD before eMMC, so a broken eMMC install is recoverable.

## What works and what doesn't

Tested on one Green (October 2026):

| | |
|---|---|
| Starting from internal storage, no SD card | Works |
| Umbrel's web page at `http://umbrel.local` | Works |
| Restarting from the Umbrel page | **Unreliable.** The box may not come back. Unplug it for 15 seconds, then plug it in again. The cause isn't known yet. |
| Updating from the Umbrel page | **Doesn't work. Don't press Update.** The tested build always starts the same system copy, and Umbrel's updater would pick files for a different processor. |

Written since then, and **not yet tested on a Green**:

- a start-up script (`image/boot.cmd`) that switches between two system copies (A/B) and goes back if the new one doesn't start. Its logic passes in an emulator (QEMU);
- a U-Boot fix from Home Assistant OS that the script needs in order to write to the internal storage (eMMC);
- a guard that blocks Umbrel's own update files, and `green-update`, which installs updates built for the Green. No updates have been published.

What is proven and what is a guess: [docs/RESTART-AND-UPDATES.md](docs/RESTART-AND-UPDATES.md). Hardware test plan: [docs/TESTING-UPDATES.md](docs/TESTING-UPDATES.md).

## What had to change

| Problem | Fix |
|---|---|
| UmbrelOS has no Green bootloader | Nabu Casa's Green U-Boot from [NabuCasa/buildroot-installer](https://github.com/NabuCasa/buildroot-installer), written at sector 64 |
| GRUB (EFI) never ran its config under that U-Boot | Tested build: boot the kernel directly with `/extlinux/extlinux.conf`. New builds: an A/B U-Boot script (untested on hardware) |
| U-Boot can't write to the eMMC in DDR52 mode | Home Assistant OS's HS200 patch, added by `image/add-uboot-emmc-fix.sh` (untested on hardware here) |
| Windows rewrites the primary GPT header of any SD card it sees, so Linux finds no partitions | Kernel argument `gpt`, so Linux uses the backup GPT |
| SD card tuning at SDR104 fails on some boots (`All phases bad`) | Remove `sd-uhs-sdr104` from the SD controller in the device tree |

## Repository layout

- `umbrel-patch/` — patch for the UmbrelOS 2.0.0 source (commit `9298257b`) that adds a Green board layer. `build-green-bundle.sh` builds the base image and an update bundle; `build-arm64-baseline.sh` builds Umbrel's unmodified ARM64 image for comparison.
- `image/build-green-image.sh` — turns that UmbrelOS image into a Green image (bootloader, A/B boot script from `image/boot.cmd`, `gpt`, device tree).
- `device/` — `green-update` and the update guard, built into the image by the patch.
- `installer/` — eMMC installer built on Nabu Casa's buildroot-installer. `umbrel-flash` replaces `haos-flash`: it reads the UmbrelOS image from a raw region 1 GiB into the SD card, checks its SHA-256, writes it to the eMMC, reads the eMMC back, then powers off. `test-umbrel-flash.sh` tests it on a PC.
- `windows/` — guarded PowerShell writers used to put the installer and the image on the SD card. They refuse to run unless the disk matches a hard-coded USB card ID, size and path: **edit those values for your own card reader before use.** They look for the image files in their own folder.
- `tests/` — boots a stand-in image in QEMU to check the slot logic. Runs on every pull request.
- `docs/` — investigation notes, hardware test plan and licensing notes.

No disk images, U-Boot files or device tree files are included. The build steps below show where they come from. UmbrelOS is under the [PolyForm Noncommercial License](https://polyformproject.org/licenses/noncommercial/1.0.0), so build the image yourself, for noncommercial use.

## Build

These steps produce the new, hardware-untested build. For the build tested in October 2026, use commit `2bc6f51`.

Linux (or WSL2) with Docker, Buildroot prerequisites, `sgdisk`, `mtools`, `device-tree-compiler`, `u-boot-tools` and `gcc-aarch64-linux-gnu`. Run the commands from this repository's folder.

1. **Nabu U-Boot and installer**: clone [NabuCasa/buildroot-installer](https://github.com/NabuCasa/buildroot-installer), add the eMMC fix, and build it once:
   ```bash
   git clone https://github.com/NabuCasa/buildroot-installer
   bash image/add-uboot-emmc-fix.sh buildroot-installer
   make -C buildroot-installer green_installer
   ```
   This produces `output/green_installer/images/u-boot-rockchip.bin`.
2. **UmbrelOS for the Green**: build the device tree, then the image and bundle from a clean Umbrel checkout. The script applies the patch itself:
   ```bash
   bash image/build-green-dtb.sh rk3566-ha-green.dtb
   git clone https://github.com/getumbrel/umbrel
   bash umbrel-patch/build-green-bundle.sh 2.0.0 umbrel \
     buildroot-installer/output/green_installer/images/u-boot-rockchip.bin rk3566-ha-green.dtb
   ```
   This writes `umbrelos-green-base.img` and the update bundle to `umbrel/packages/os/build`.
3. **Green image**:
   ```bash
   bash image/build-green-image.sh umbrel/packages/os/build/umbrelos-green-base.img \
     buildroot-installer/output/green_installer/images/u-boot-rockchip.bin umbrelos-green.img
   ```
4. **Installer**: put the SHA-256 printed in step 3 into `UMBREL_IMAGE_SHA256` in `installer/umbrel-flash`, and its size in MiB (rounded up) into `UMBREL_IMAGE_MIB`. Run `installer/apply-overlay.sh <buildroot-installer checkout>`. It copies `umbrel-flash` and the autostart unit into the installer overlay and rebuilds. Run `installer/test-umbrel-flash.sh` to test the flash script.

## Install

1. Write the installer image (`output/green_installer/images/boot.img.xz`, decompressed) to the start of a microSD card of at least 16 GB.
2. Write the UmbrelOS Green image to the same card **at byte offset 1 GiB (1073741824)**, without touching the installer. `windows/write-umbrel-region.ps1` does this and verifies it; on Linux use `dd if=umbrelos-green.img of=/dev/sdX bs=1M seek=1024 conv=fsync`.
3. Unplug the Green, insert the card, power on. The LED blinks fast while it verifies and copies UmbrelOS (10–20 minutes).
4. When the LED stays solid and the Green powers off, remove the card and power on again. If the LED turns off and the Green stays on, the install failed: the eMMC was not written or failed verification.
5. Open `http://umbrel.local`.

## Testing from SD first (optional)

The Green image also boots straight from microSD (write it at offset 0). That runs UmbrelOS without touching the eMMC.

## Back to Home Assistant

Write Nabu Casa's official Green installer (from the [buildroot-installer releases](https://github.com/NabuCasa/buildroot-installer/releases)) to a microSD card and boot from it. It reinstalls Home Assistant OS on the eMMC.

## Related project

[JenerOS](https://github.com/PrimeExtremo/JenerOS) for the Green is a separate project with its own code. Nothing here is needed for it.

## License

Not chosen yet. `umbrel-patch/umbrel-green-experimental.patch` contains parts of UmbrelOS and falls under the [PolyForm Noncommercial License 1.0.0](https://polyformproject.org/licenses/noncommercial/1.0.0). `installer/umbrel-flash` is derived from Nabu Casa's GPL-2.0-or-later installer. Details: [docs/LICENSING.md](docs/LICENSING.md).

## Credits

- [Umbrel](https://github.com/getumbrel/umbrel) — UmbrelOS
- [Nabu Casa](https://github.com/NabuCasa/buildroot-installer) — Green U-Boot, kernel and the installer this is built on
- [Home Assistant OS](https://github.com/home-assistant/operating-system) — U-Boot eMMC fix and device tree
- [Rugix](https://github.com/rugix/rugix) — the A/B update system UmbrelOS uses
