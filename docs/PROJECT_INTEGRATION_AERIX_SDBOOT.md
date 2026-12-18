# AERIX + SD Boot Integration Plan

## Purpose

Unify the AERIX Linux userspace/server project and the MT6768 SD-boot research under one Realme Pad project. This is a coordination and architecture integration: bootloader research, kernel work, root filesystem, and server services remain separate components with explicit interfaces.

Target device: Realme Pad (RMP2102 / RMP6768), MediaTek MT6768, ARM64.

## Component boundaries

| Component | Responsibility | Current source / baseline |
|---|---|---|
| AERIX OS | Linux distribution integration, root filesystem, init, service management, dashboard, server stack | This repository |
| SD Boot | Boot selection, removable microSD discovery, rootfs handoff, Android fallback and recovery research | This branch's MT6768 SD-boot research |
| Kernel | Hardware support and Linux kernel configuration/build | https://github.com/nandesh619/android_kernel_realme_server, branch `aerix-docker`, audited commit `016e700917a45f63e10f94cc2885e975f52d2f76` |
| Debian / Alpine userspace | Independent ARM64 rootfs experiments; Debian uses systemd, Alpine uses OpenRC | AERIX rootfs workflows/artifacts |
| Android fallback | Preserve the existing Android boot path as the recovery/default path | Existing device boot chain; no changes authorized by this plan |

## Agreed architecture direction

1. Keep the existing Android boot path recoverable and unchanged during research.
2. Use the existing AERIX kernel baseline; do not rebuild or replace it unless a specific audited requirement is missing.
3. Keep Debian ARM64 and Alpine ARM64 as separate rootfs experiments on removable microSD; select only one for a given boot test.
4. Investigate the MediaTek LK boot flow and SD boot selection before choosing a second-stage loader.
5. Treat SD boot selection and Android fallback as unproven until device-specific LK/recovery evidence exists. A missing SD card or failed root mount must not be assumed to return automatically to Android.
6. Keep the kernel, DTB/DTBO, bootloader and partition-writing questions behind separate safety gates.
7. Do not assume that Docker working on Android proves Docker networking or Docker operation under either Linux distribution. Test those independently after that distribution boots.

## Boot flow to validate (not yet implemented or proven)

```text
Power on
  |
MediaTek LK / existing boot chain
  |
Can a supported custom boot path be selected?
  | yes                         | no
Load validated kernel/initramfs  Normal Android boot path
  |
Linux MMC driver discovers microSD
  |
Mount selected Linux rootfs by PARTUUID
  |
switch_root to selected distribution
```

The exact LK/custom-image entry method and any fallback behaviour remain open research questions. The Linux kernel, not necessarily LK or U-Boot, is expected to discover the microSD. A failed mount does not guarantee an Android fallback. Debian and Alpine are alternative rootfs experiments; neither is selected yet. See docs/SD_BOOT_FEASIBILITY_AND_NEXT_GATES.md for the detailed feasibility audit.

## SD Boot feasibility review

The closest reference is the Redmi 9 MT6768-family LK → second-stage U-Boot → Linux design. It is not a Realme Pad port and its board data, memory map, boot image details and bootloader patches must not be copied. The first prototype should investigate LK loading a validated kernel/initramfs while Linux mounts the microSD rootfs. A U-Boot port is deferred. Detailed evidence and gates: [SD Boot feasibility audit](SD_BOOT_FEASIBILITY_AND_NEXT_GATES.md).

## Verified kernel baseline

- Repository: https://github.com/nandesh619/android_kernel_realme_server
- Branch: `aerix-docker`
- Audited commit: `016e700917a45f63e10f94cc2885e975f52d2f76`
- Kernel release string: `4.14.311-g016e700917a4`
- Compiler: Android Clang 17.0.2
- Architecture/platform: ARM64 / MT6768
- Docker 25.0.5 was previously run on Android with this kernel family.
- Docker bridge, veth and NAT have not yet been demonstrated under either Debian or Alpine.

## Open verification items

- Confirm exact LK boot capabilities, supported boot sources and any non-persistent boot support on this device.
- Inspect SD controller/device-tree configuration and confirm removable-card detection at the relevant boot stage.
- Determine whether a second-stage bootloader is necessary and whether it can be introduced without compromising Android recovery.
- Confirm the exact microSD partition layout and rootfs mount strategy.
- Verify live `/proc/config.gz`, `/proc/cmdline`, block devices, USB gadget state and pstore/ramoops runtime configuration.
- Validate initramfs handoff and separately prove Android fallback behaviour; do not infer fallback from SD removal or mount failure.
- After a distribution boots: test cgroups, OverlayFS, bridge, veth, NAT, DNS and Docker independently.
- Define SELinux handling for Alpine separately from Android's loaded SELinux policy. Do not assume Android's enforcing state transfers to Alpine.

## Initramfs design

The distro-neutral early-boot design and first-boot test criteria are documented in [INITRAMFS_DESIGN_AND_TEST_MATRIX.md](INITRAMFS_DESIGN_AND_TEST_MATRIX.md). It is a design document only, not a bootable image.

## Safety gates

This integration branch is documentation/research coordination only.

- No boot, vendor_boot, DTB, DTBO, GPT or other partition writes.
- No bootloader unlock, relock or flashing instructions.
- No automatic ADB/Fastboot actions.
- No repacking or replacing stock DTB/DTBO as part of this plan.
- Backups, hashes and a tested recovery method must precede any future device-write proposal.
- Any future boot test must first establish a non-persistent or otherwise independently recoverable method.

## Implementation sequence

1. Complete read-only device and boot-chain audit.
2. Finish LK/SD boot feasibility research.
3. Select and document the safest reversible boot mechanism.
4. Prepare distro-neutral initramfs integration and validate Debian/Alpine rootfs artifacts separately without device writes.
5. Review boot artifacts, DTB assumptions, recovery path and checksums.
6. Perform a non-persistent boot test if the device supports it.
7. Validate the selected distribution's hardware and storage.
8. Validate Docker networking on the selected distribution.
9. Add the AERIX dashboard and selected server services.

## Project scope

The planned server stack is Radarr, Sonarr, Prowlarr, qBittorrent, FlareSolverr, Bazarr, Seerr, Cleanuparr, Beszel and Jellyfin. Lidarr, Profilarr and Maintainerr are excluded. Jellyfin transcoding and Tailscale are not current requirements.

This document does not merge repositories or kernel source trees. It establishes one project architecture while retaining separate component repositories and branches until their interfaces and histories have been reviewed.
