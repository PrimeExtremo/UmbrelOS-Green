# Licensing notes

This repository has no license yet, so by default nobody else may reuse the original parts. The choice is the owner's. This is a reading of the upstream licenses, not legal advice.

| Files | Based on | Upstream license | What that allows here |
|---|---|---|---|
| `umbrel-patch/umbrel-green-experimental.patch` | [getumbrel/umbrel](https://github.com/getumbrel/umbrel) | [PolyForm Noncommercial 1.0.0](https://polyformproject.org/licenses/noncommercial/1.0.0) | Sharing changes for noncommercial use, with the license terms or their URL. It can't be relicensed as MIT or GPL. |
| `installer/umbrel-flash`, `installer/install-autostart.service` | `haos-flash` and the unit file in [NabuCasa/buildroot-installer](https://github.com/NabuCasa/buildroot-installer) | GPL-2.0-or-later (`COPYING`) | Sharing under GPL-2.0-or-later. |
| Everything else | Written for this project | None | Any license. |

`image/add-uboot-emmc-fix.sh` downloads a U-Boot patch and doesn't include it. The patch is under U-Boot's license, GPL-2.0-or-later.

**Suggestion:** GPL-2.0-or-later for the repository, with the Umbrel patch marked as an exception under PolyForm Noncommercial. The flash script needs GPL anyway, so this keeps it to two licenses. MIT for the original files is also possible, but makes three.

Don't publish built images or update bundles without thinking it through. They contain UmbrelOS (noncommercial use only), GPL software whose source must be offered, and Rockchip's binary DDR and BL31 files, which have their own license.
