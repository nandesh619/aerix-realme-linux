# AERIX Realme Linux

Experimental Linux bring-up and server platform for the Realme Pad (RMP2102 / RMP6768, MediaTek MT6768, ARM64).

## Distribution strategy

AERIX is evaluating **two alternative userspace tracks**:

- **Debian ARM64** — glibc, APT/dpkg and systemd.
- **Alpine ARM64** — musl, APK and OpenRC.

These are separate development experiments, not two Linux systems to install together. The tablet will eventually run only one selected Linux distribution at a time. No winner has been selected; both remain experimental until device-level tests are complete. Android is to remain the preserved recovery/default system during bring-up.

See [Shared kernel and Debian/Alpine experiments](docs/SHARED_KERNEL_DEBIAN_ALPINE_EXPERIMENTS.md).

## Shared kernel strategy

Use one canonical Realme Pad kernel source branch and CI build pipeline:

- Repository: https://github.com/nandesh619/android_kernel_realme_server
- Branch: `aerix-docker`
- Audited baseline commit: `016e700917a45f63e10f94cc2885e975f52d2f76`
- Release: `4.14.311-g016e700917a4`
- Canonical build workflow: `aerix-docker-kernel.yml` in the kernel repository.

Do not create separate Debian and Alpine kernel forks or silently build from another kernel tree. Distribution-specific userspace, initramfs, boot configuration and services remain separate. A shared kernel remains subject to validation against both distributions.

## Boot and safety status

The intended research direction is a reversible Linux boot path with the Linux root filesystem on removable microSD, while preserving Android. This is not yet proven on the Realme Pad.

- The exact LK/custom-image path and active DTB/DTBO are not verified.
- Linux microSD discovery and rootfs handoff need live-device evidence.
- Automatic Android fallback on SD removal or failed root mount is not proven.
- Docker 25.0.5 previously ran on Android with host networking; this does not prove Docker networking or Docker operation under Debian or Alpine.
- No workflow may invoke ADB/Fastboot, flash partitions, change the bootloader, partition storage or reboot a device.

The existing kernel artifacts are diagnostic/build outputs, not validated flashable images. Do not flash them.

## Current next gate

Complete the [Realme Pad Gate A read-only capture](docs/REALME_PAD_GATE_A_READONLY_CAPTURE.md), then compare the live device tree, MMC/SD controller, USB gadget state and memory reservations against the audited kernel artifacts. Continue to follow the [SD boot feasibility gates](docs/SD_BOOT_FEASIBILITY_AND_NEXT_GATES.md).

## Project scope

The planned server stack remains Radarr, Sonarr, Prowlarr, qBittorrent, FlareSolverr, Bazarr, Seerr, Cleanuparr, Beszel and Jellyfin. Lidarr, Profilarr and Maintainerr are excluded. Jellyfin transcoding and Tailscale are not current requirements.

## Rootfs build pipelines

The userspace repository has independent, manual rootfs builders:

- **Debian ARM64:** `.github/workflows/debian-rootfs.yml` builds a Debian 13 Trixie minbase rootfs using debootstrap and QEMU user emulation for the ARM64 second stage.
- **Alpine ARM64:** `.github/workflows/rootfs.yml` builds the Alpine minirootfs.

Both workflows package userspace archives and checksums only. They do not build or include the kernel, device-specific initramfs, DTB/DTBO, boot image or partition layout. Neither artifact is bootable by itself. Debian 13 Trixie is the current stable suite (13.8 as of November 21, 2026). Its systemd 257 userspace has a minimum upstream kernel baseline of 3.15, but 5.4 is recommended; the AERIX candidate kernel is 4.14, so boot and service-manager behavior must be tested on-device before selecting Debian. Keep Alpine as a parallel experiment until comparative device tests are complete.
