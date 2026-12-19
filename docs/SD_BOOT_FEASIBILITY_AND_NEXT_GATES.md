# SD Boot feasibility audit and implementation gates

Status: offline source/artifact review plus previously collected read-only Android evidence. No device was accessed during the 2026-12-19 audit; no boot image, partition or bootloader was modified.

## Executive decision

**microSD as the Linux root filesystem is technically promising. Debian ARM64 and Alpine ARM64 remain separate rootfs experiments; neither has been selected. A proven automatic SD-insertion dual-boot mechanism for the Realme Pad does not yet exist.**

The closest demonstrated MT6768-family reference is https://github.com/hataketsu/mt6768-mainline-notes. It documents Debian 13 on a Xiaomi Redmi 9 using MediaTek LK, a second-stage U-Boot payload and mainline Linux 6.18. Linux, not U-Boot, discovers and mounts the microSD root filesystem. This is useful proof of a related architecture, not a drop-in solution for the Realme Pad.

## Critical reference-device differences

The reference is Xiaomi Redmi 9 (lancelot), MT6769T/MT6768-family, not Realme Pad RMP6768. Its working configuration uses mainline Linux 6.18 and a custom U-Boot port under LK. Its companion downstream 4.14 work is separate.

Do not transfer its DTB/DTBO, board DTS, DRAM map, reserved-memory carveouts, boot image offsets, header assumptions, AVB details, recovery partition layout, boot keys, fastboot behaviour, U-Boot binaries or patches to the Realme Pad without independent evidence.

## Realme Pad evidence already collected

The Realme Pad downstream kernel source contains an MT6768 base DTS and a separate removable-SD host description. Prior research identifies msdc1 as the removable SD host, with host_function = MSDC_SD, no-mmc, no-sdio and card-detect GPIO 18.

The source defconfig includes MMC, MMC block, MediaTek MMC host, ext4 and initramfs support. The current AERIX kernel artifact also has ext4, VFAT and related support. These are static source/config findings only.

Current AERIX kernel baseline:
- Repository: https://github.com/nandesh619/android_kernel_realme_server
- Branch: aerix-docker
- Audited commit: 016e700917a45f63e10f94cc2885e975f52d2f76
- Release: 4.14.311-g016e700917a4
- Compiler: Android Clang 17.0.2

Do not substitute the older Build 2 ArrowOS kernel as the current baseline.

## Offline kernel and DTB audit — 2026-12-19

Audited kernel artifact:
- Repository: https://github.com/nandesh619/android_kernel_realme_server
- Workflow run: 50400562511
- Artifact: 17272958536 (AERIX-Docker-Kernel-317c62534c1d16e7b785c1dfab4ff1840dc9f402.zip)
- Kernel source commit: 016e700917a45f63e10f94cc2885e975f52d2f76
- Kernel release: 4.14.311-g016e700917a4

The artifact archive and its internal SHA256SUMS were checked. The artifact contains Image, Image.gz, Image.gz-dtb, final kernel config, System.map and four DTBs. The concatenated DTB at the end of Image.gz-dtb is byte-for-byte identical to the artifact's dts/mt6768.dtb (SHA256 08b09cab74a8ef4dad3aa3f1e3702e4828aa181e47b2b9c5ba4d25444076f1d1).

### Required built-in kernel options

The final config contains these required early-boot options as built-ins (y):
- CONFIG_BLK_DEV_INITRD, CONFIG_RD_GZIP
- CONFIG_DEVTMPFS, CONFIG_DEVTMPFS_MOUNT
- CONFIG_PROC_FS, CONFIG_SYSFS, CONFIG_TMPFS
- CONFIG_MMC, CONFIG_MMC_BLOCK, CONFIG_MMC_MTK_PRO
- CONFIG_EXT4_FS
- CONFIG_BINFMT_ELF
- CONFIG_USB_GADGET, CONFIG_USB_F_RNDIS, CONFIG_USB_CONFIGFS_RNDIS
- CONFIG_NET, CONFIG_UNIX

The kernel System.map also contains MMC block and MediaTek MSDC driver symbols, including mmc_start_host, mmc_add_host and msdc_* functions. This confirms compiled code is present in the artifact; it does not prove the driver successfully probes the tablet's removable slot at Linux boot.

### Candidate DTB versus previously collected live Android DT

The embedded mt6768.dtb contains:
- /msdc@11230000: MediaTek MSDC, 8-bit bus, non-removable (candidate eMMC host).
- /msdc@11240000: MediaTek MSDC, 4-bit bus, max-frequency 200 MHz, no-mmc, no-sdio, host_function present, card-detect GPIO property present, status okay (candidate removable SD host).

Previously collected live Android DT evidence for /sys/firmware/devicetree/base/msdc@11240000 reported compatible MediaTek msdc, status okay, 4-bit bus and 200 MHz max frequency. This is a promising node-level match to the embedded candidate DTB. It is not a full live-DT/DTBO comparison: chosen, memory, reserved-memory, pinctrl, GPIO polarity and all overlays still need capture and comparison. Do not treat this partial match as proof the DTB is safe to boot.

### Boot image boundary

The kernel artifact is not an Android boot image. It does not contain a verified Realme Pad boot header, vendor_boot image, LK payload or tested handoff wrapper. Image.gz-dtb being internally consistent does not establish that LK accepts it, that its DTB is selected by the tablet's boot chain, or that a reversible temporary boot method exists.

### Initramfs review

The current Debian initramfs uses a 30-second block-partition scan and identifies the rootfs by the AERIX marker after a read-only ext4 mount with noload. It then remounts the selected partition read-write and uses BusyBox switch_root. This matches the known MBR card, which has no usable GPT PARTUUID.

Static review flags still open:
- Runtime support for BusyBox mount -o move and switch_root has not been exercised on the target kernel.
- No fsck or explicit filesystem health gate is run before the writable mount.
- The marker scan may probe other ext4 partitions; the marker reduces accidental selection but is not a cryptographic identity check.
- The 30-second scan and MMC enumeration timing have not been tested on the tablet.
- Emergency-shell access and USB RNDIS are not proven in this initramfs boot context.

The initramfs/rootfs artifact is therefore still an offline prototype, not a device-ready image.

## Evidence matrix

| Claim | Status |
|---|---|
| Kernel source contains removable SD host description | Supported by source research |
| Kernel config has MMC / ext4 / initramfs support | Supported by source and artifact audit |
| Active DT/overlay enables the correct SD slot | Not proven |
| Running kernel sees the microSD card | Needs live device evidence |
| LK can load a custom Linux/U-Boot image on this tablet | Not proven |
| LK or U-Boot can directly read the SD card | Not proven; do not assume |
| Linux can mount a Debian or selected Linux rootfs from microSD | Plausible, not tested |
| Card removal automatically selects Android | Not proven |
| Failed Linux boot automatically falls back to Android | Not proven |
| Safe non-persistent custom boot is supported | Not proven |

## Boot architecture options

### Option A — Existing LK launches a custom Linux boot image; Linux mounts SD root

This is the simplest first proof if the Realme Pad boot chain can launch a custom image using a verified reversible method. LK loads kernel and initramfs from a supported internal boot path; Linux MMC discovers the microSD root partition.

Advantages:
- U-Boot does not need SD-controller support.
- Reuses the existing downstream 4.14 kernel.
- Proves the selected Linux rootfs and USB SSH independently of a full boot menu.

Unknowns:
- Realme Pad LK image format, accepted header, compression and AVB expectations.
- Device-specific DTB and memory handoff.
- Which boot/recovery path can be used without replacing normal Android.
- Whether temporary boot is supported.

This option does not automatically create SD-insertion boot selection.

### Option B — LK launches second-stage U-Boot, then Linux mounts SD root

This could eventually provide a boot menu. The Redmi 9 reference demonstrates the concept on another MT6768-family board.

Risks:
- Requires a Realme Pad-specific U-Boot port and LK handoff.
- U-Boot may not support the Realme Pad SD controller; the reference U-Boot did not.
- DRAM and reserved-memory handoff must be exact.
- Adds another bootloader failure point.

**Decision:** do not start a U-Boot port yet. First establish whether Option A can be tested reversibly. Revisit Option B only if a real boot selector is required and device-specific LK/DRAM evidence is available.

## Gate A — read-only evidence from the actual tablet

Capture without writes:
1. Exact model, board identifiers, boot reason, kernel release and full /proc/cmdline.
2. /proc/bootconfig if present.
3. Live device-tree model, compatible, chosen, memory and reserved-memory.
4. Live DTB and active overlay evidence; compare with candidate source DTB/DTBO.
5. MMC hosts, bound drivers, card-detect state, card capacity and block-device identity.
6. Read-only partition map, filesystem UUIDs and boot/recovery/vbmeta metadata.
7. Exact stock boot and vendor_boot copies where present, with SHA-256 hashes. Do not repack or flash them.
8. Recovery route and whether a supported non-persistent boot command exists, established from device-specific evidence.

Do not publish NVRAM/NVDATA contents or secrets.

## Gate B — offline artifact evidence

1. Pin the current AERIX kernel source commit and successful build artifact.
2. Confirm MMC host, MMC block, ext4, initramfs and USB RNDIS dependencies are built-in for early boot, or prove modules can load before root mount.
3. Compare compiled base DTB plus candidate overlay against live Android device tree.
4. Audit memory and reserved-memory handoff from LK; never infer memory layout from total RAM alone.
5. Inspect actual Android boot image header and vendor boot layout without modifying them.
6. Audit the existing marker-based MBR-compatible initramfs; before device boot, add a tested filesystem health gate and verify BusyBox mount-move/switch_root behavior, MMC enumeration timing and emergency-shell access. A PARTUUID is not available on the currently inspected MBR card.
7. Keep Android fallback explicit and tested. Do not claim missing SD or mount failure automatically returns to Android unless the boot chain supports it.

## Gate C — first boot proof

Only after Gates A and B pass and recovery is independently established:
- Prefer a non-persistent boot method if supported.
- First success: a minimal Linux shell reachable through USB RNDIS/SSH; the distribution can be selected after comparing rootfs artifacts.
- Do not test Docker, Wi-Fi, media services or desktop simultaneously.
- Confirm normal Android boot still works after the test.
- No preloader, LK, GPT, NVRAM, NVDATA or persistent boot-chain writes in the first prototype.

No flash commands are included.

## After a Linux distribution boots

Test in order:
1. SD stability, filesystem integrity and reboot behaviour.
2. USB RNDIS and SSH.
3. RAM pressure, CPU thermals and charging.
4. Wi-Fi firmware/userspace.
5. cgroups and namespaces.
6. OverlayFS and ext4-backed Docker data.
7. Docker bridge, veth, NAT, DNS and port publishing.
8. AERIX dashboard and server services.

Docker 25.0.5 running on Android with host networking is useful evidence, but does not establish Docker bridge networking or Docker operation under Debian or Alpine.

## Current next action

The offline audit confirms the kernel artifact has the required built-in MMC/MediaTek MSDC, ext4, initramfs, devtmpfs and USB RNDIS options. Its embedded mt6768.dtb contains an enabled 4-bit MSDC node at 0x11240000 that partially matches the previously captured live Android node. The remaining blockers are the full live DT/DTBO and memory comparison, LK/boot-image format and reversible boot-path proof, plus initramfs runtime validation. Gate A still requires a fresh read-only capture from the tablet. Debian and Alpine remain alternative rootfs tracks. No new kernel build, U-Boot port, partitioning or flashing is justified yet.


## Gate B follow-up — live DT identity and overlay audit — 2026-12-19

A fresh read-only Gate A capture was supplied after the earlier offline audit. It identifies the tablet as Realme Pad LTE RMP2102 / Android 13. The live tree reports:

- root model: `MT8786V/CA`
- root compatible: `mediatek,MT6768`
- live `/msdc@11230000`: enabled, 8-bit
- live `/msdc@11240000`: enabled, 4-bit, 200 MHz, `host_function = 1`
- the two controllers are bound to the live platform devices `11230000.msdc` and `11240000.msdc`; MMC hosts `mmc0` and `mmc1` are present and the SD card appears as `mmcblk1`.

The running kernel reported by the tablet is `4.14.311-g5b8071237781`, whereas the candidate artifact audited above is `4.14.311-g016e700917a4`. They are not the same kernel build. Do not treat the current Android driver's successful SD detection as runtime proof for the candidate artifact.

### Candidate artifact build configuration and DT layering

The candidate artifact's `final.config` sets:

- `CONFIG_BUILD_ARM64_APPENDED_DTB_IMAGE=y`
- `CONFIG_BUILD_ARM64_DTB_OVERLAY_IMAGE=y`
- appended DTB names: `mediatek/mt6768`, `mediatek/oppo8786`, `mediatek/oppo8786_wlan`, `mediatek/oppo8786_21697`
- DTBO names: `mediatek/oppo8786`, `mediatek/oppo8786_wlan`, `mediatek/oppo8786_21697`

The artifact's `dts/mt6768.dtb` is the generic MT6768 base (its root model string is `MT6768`, and compatible is `mediatek,MT6768`). The tablet's live root model string is `MT8786V/CA`, although its compatible is also `mediatek,MT6768`. This is a material identity difference that the earlier MSDC-node-only comparison did not expose. It may be explained by the board-specific DT overlay or by a different active base DTB, but the available capture does not establish which. The bootargs expose `androidboot.dtb_idx=0` and `androidboot.dtbo_idx=0`; these indices alone do not identify the exact selected blobs or prove that the artifact's overlay order matches the device's DTBO partition.

The source `cust_mt6768_msdc.dtsi` defines:
- `msdc0`: 8-bit eMMC, non-removable, no SD/SDIO.
- `msdc1`: 4-bit SD, no MMC/SDIO, `host_function = MSDC_SD`, `cd-gpios = <&pio 18 0>`, and VMMC/VQMMC regulator and clock references.
- separate MSDC1 default/SDR50/SDR104/DDR50 pinctrl states.

This source is consistent with the observed controller roles and the candidate DTB's basic MSDC layout. However, the live capture did not provide a byte-for-byte extracted active DTB/DTBO pair or enough decoded properties to compare the entire MSDC1 node, GPIO polarity, pinctrl groups, regulators, clocks and interrupt wiring. The controller-level match remains partial, not a full compatibility pass.

### Memory and boot-chain result

The live capture shows about 2.86 GiB reported by Linux and lists reserved-memory regions including SCP, modem/CCCI, framebuffer, pstore and other vendor carveouts. That is not enough to validate a candidate handoff: the exact live `/memory/reg`, every reserved-memory `reg`/size/no-map property, chosen bootargs and the LK-provided memory map must be compared against the candidate base DTB plus the exact selected overlays. Do not reconstruct these from MemTotal.

The capture also confirms that boot, vendor_boot, dtbo, lk and lk2 partitions exist, and bootargs report DTB/DTBO indices 0. It does not establish the Android boot header version, vendor_boot table contents, image offsets, LK accepted payload format, AVB/signature requirements, or a non-persistent boot command. No stock boot/vendor_boot/dtbo image was copied and hashed in this capture.

### Gate B decision after the new evidence

**Gate B remains blocked / incomplete.** Positive evidence: the candidate has built-in early-boot MMC/SD, ext4, initramfs, devtmpfs and USB RNDIS support; the candidate DTB has the expected controller addresses; the live device binds both MSDC controllers and detects its SD card; and the source describes the SD host as MSDC1 with GPIO 18 card detect.

Blocking evidence:
1. Candidate kernel release differs from the currently running tablet kernel.
2. Candidate generic base model `MT6768` differs from the live root model `MT8786V/CA`; exact base/overlay selection is unresolved.
3. Full live DTB plus selected DTBO comparison, especially memory/reserved-memory, pinctrl, GPIO, regulators, clocks and interrupts, is not complete.
4. LK/boot/vendor_boot image format, AVB expectations and reversible non-persistent boot method are not established.
5. Initramfs runtime behaviour remains untested on the candidate kernel.

**Next work:** obtain read-only copies and hashes of the active stock DTB/DTBO and boot/vendor_boot metadata using a narrowly scoped capture; decode them offline and compare against the exact candidate base and overlays. Do not dump NVRAM/NVDATA. Do not flash, write partitions, replace LK, or start a U-Boot port based on the present evidence.
