# MT6768 microSD-root / dual-boot research

Status: research only. No device commands, flashing, partition writes, or changes to the main branch.

## Decision summary

The Doogee RK3562 project is an architectural example, not a compatible image. A closer reference exists: `hataketsu/mt6768-mainline-notes` boots Debian from microSD on a Redmi 9 (MT6768-family) by running a second-stage U-Boot under MediaTek LK.

For AERIX, the promising target is **Linux root filesystem on microSD while Android remains on internal eMMC**. This is not yet proof of true SD-first boot from BootROM. The likely initial chain is:

```
MediaTek BootROM -> internal preloader -> internal LK
  -> AERIX boot image (kernel / optional second-stage U-Boot + initramfs payload)
  -> Linux kernel
  -> initramfs finds microSD by PARTUUID and switch_root
  -> Alpine rootfs on microSD
```

Removing the microSD should leave the stock Android boot path available, provided we do not overwrite the Android boot chain or default boot target. That fallback is a design goal, not yet tested.

## Evidence collected

### 1. Same SoC family reference

`hataketsu/mt6768-mainline-notes` documents Debian 13 on a Xiaomi Redmi 9 using MT6768-family silicon. It runs LK -> second-stage U-Boot -> Linux and mounts the root filesystem from microSD.

Important implementation detail: that U-Boot build cannot access the SD controller. LK loads U-Boot and the Linux kernel/DTB payload into RAM from an Android boot image; Linux then probes the SD card and mounts its root partition. The project also documents strict requirements for LK-compatible gzip kernel payloads, Android boot-image layout, AVB footer, and reserved-memory handoff.

Do not copy its Redmi 9 DTB, memory constants, boot image offsets, or board patches directly. They are device-specific.

Reference: https://github.com/hataketsu/mt6768-mainline-notes

### 2. Realme Pad SD host evidence

The Realme Pad kernel source `Realme-Pad-Dev/android_kernel_realme_RMP6768`, branch `arrow-13.1`, contains:

- `arch/arm64/boot/dts/mediatek/mt6768.dts`
- `arch/arm64/boot/dts/mediatek/cust_mt6768_msdc.dtsi`
- `msdc1` is described as a removable SD host (`host_function = MSDC_SD`, `no-mmc`, `no-sdio`, card-detect GPIO 18).
- `RMP6768_defconfig` has `CONFIG_MMC=y`, `CONFIG_MMC_BLOCK=y`, `CONFIG_MMC_MTK_PRO=y`, `CONFIG_EXT4_FS=y`, and `CONFIG_BLK_DEV_INITRD=y`.

This is strong static evidence that the existing downstream kernel has the required SD/MMC block and ext4 support built in. It is not yet proof that the exact active DT overlay, card-detect wiring, and live kernel configuration on this tablet match the source.

Kernel source: https://github.com/Realme-Pad-Dev/android_kernel_realme_RMP6768/tree/arrow-13.1

### 3. Current AERIX baseline

The current project baseline remains:

- Realme downstream 4.14 kernel
- Alpine ARM64 rootfs + OpenRC
- headless first boot
- USB RNDIS/SSH management
- microSD root filesystem target
- build/inspection only; no automatic flashing

Current project README and bring-up gates remain authoritative. Mainline Linux and U-Boot are research items, not replacements for the current baseline.

## Proposed implementation sequence

### Gate A — read-only device evidence (requires tablet access)

Capture and archive, without modifying partitions:

1. `/proc/cmdline`, `/proc/bootconfig` if present, `/proc/device-tree/model`, `/proc/device-tree/compatible`.
2. `/sys/firmware/fdt` or a live DTB dump, plus `/proc/device-tree/chosen` and `/proc/device-tree/reserved-memory`.
3. `ls -l /dev/block/by-name`, `lsblk`, `blkid`, and `/sys/class/mmc_host/*` inventory.
4. Live MMC host/controller binding and card-detect details for the microSD slot.
5. Current boot/recovery image metadata and AVB/vbmeta state; pull images read-only and hash them.
6. Existing recovery route and exact known-good boot image before any test.

Do not infer the active overlay from the RMP6768 codename. Compare the live DT with the base DTB and candidate DTBOs first.

### Gate B — offline kernel/rootfs audit

1. Pin the exact kernel commit used by the successful AERIX build (not the moving branch name).
2. Verify `MMC_MTK_PRO`, block, ext4, initramfs, USB gadget and RNDIS are built-in, not modules needed before root mount.
3. Check the actual compiled DTB/DTBO for enabled `msdc1`, card-detect GPIO, pinctrl, regulator and voltage settings.
4. Build an initramfs that waits for the SD block device, mounts the unique root PARTUUID read-only initially, verifies it, then `switch_root`s to Alpine.
5. Ensure USB RNDIS/SSH starts after switch_root or from initramfs for emergency access.
6. Keep root filesystem read-only during initial memory-map and boot tests; use a separate writable data partition only after checks pass.

### Gate C — boot-chain decision

Compare two non-destructive designs before selecting one:

- **Direct LK -> Linux:** simplest SD-root test. LK loads a known-compatible kernel/boot image; initramfs mounts Alpine from microSD. This does not itself provide a polished OS chooser.
- **LK -> second-stage U-Boot -> Linux:** potential boot menu and flexible kernel selection. Port MT6768 U-Boot board support only after auditing Realme Pad DRAM, clocks, pinctrl, MMC, and LK handoff. Redmi 9 U-Boot patches are a reference, not a drop-in.

The first prototype should prove an Alpine shell over USB SSH. Desktop, Docker, Wi-Fi, and media services remain later milestones.

### Gate D — controlled boot test

No test until the tablet is physically available, backups and recovery are verified, the boot image is validated, and the fallback is documented. First test must be reversible and must not alter preloader, lk, GPT, or Android userdata. Never use a Redmi 9 boot image or DTB on the Realme Pad.

## Current conclusion

- **microSD as Linux root filesystem:** promising; kernel source and config support are present.
- **Linux boot while Android stays installed:** plausible through LK loading a custom boot image, but needs live boot-image and recovery audit.
- **automatic boot selection based on SD insertion:** not proven for this Realme Pad.
- **full standalone SD bootloader (Rockchip-style idbloader/U-Boot):** not established and should not be assumed on MediaTek.
- **best next action:** finish Gate A/B offline where possible; defer all on-device tests until the tablet is available.
