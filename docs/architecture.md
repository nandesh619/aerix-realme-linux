# AERIX Realme Pad architecture

## Distribution decision

Debian ARM64 and Alpine ARM64 are parallel, independent userspace experiments for the same Realme Pad. They are not intended to be installed together. Only one Linux distribution will be selected for device use after comparative testing; no winner is selected yet.

- Debian track: glibc, APT/dpkg, systemd.
- Alpine track: musl, APK, OpenRC.
- Each track owns its rootfs, initramfs integration, boot configuration, packages, services and test results.
- Android remains the preserved recovery/default system during bring-up.

See [Shared kernel and Debian/Alpine experiments](SHARED_KERNEL_DEBIAN_ALPINE_EXPERIMENTS.md).

## Shared kernel

Use one canonical kernel source branch and build pipeline:

- Repository: https://github.com/nandesh619/android_kernel_realme_server
- Branch: `aerix-docker`
- Audited commit: `016e700917a45f63e10f94cc2885e975f52d2f76`
- Release: `4.14.311-g016e700917a4`
- Canonical workflow: `aerix-docker-kernel.yml` in the kernel repository.

Do not maintain distro-specific kernel forks or compile a different kernel tree from this AERIX userspace repository. Any shared kernel change must go through the canonical kernel repository/pipeline and be recorded by commit and artifact checksum. If a real distribution-specific kernel requirement appears, assess it before considering a split.

## Device-tree status

- The kernel source includes an MT6768 base DTS and Oppo/Realme device-tree overlay sources.
- Base DTBs and DTBO overlays must remain separate artifacts.
- The exact overlay for this Realme Pad variant has not yet been proven.
- Compare the compiled candidate tree/overlay with the live Android device tree before any boot experiment.
- Android/vendor boot arguments and firmware paths must not be assumed valid for either Linux distribution.

## Boot direction

Research a reversible boot path that preserves Android and allows Linux to mount a distribution rootfs from microSD. The exact LK/custom-image entry method, active DTB, memory handoff, SD detection and fallback behaviour remain unproven.

Do not assume SD removal or root-mount failure automatically returns to Android. Do not start a U-Boot port unless device-specific evidence shows it is necessary.

## Validation

Run Debian and Alpine through the same independent device test matrix: boot/recovery, SD stability, USB RNDIS/SSH, Wi-Fi/firmware, RAM/thermal behaviour, cgroups, namespaces, OverlayFS, Docker storage, bridge/veth/NAT/DNS, media workloads, updates and recovery.

Docker running on Android with host networking is useful evidence only; it does not prove Docker operation or networking on either Linux distribution.

## Deferred

- Selecting Debian or Alpine as the eventual AERIX base.
- Linux dual-boot between Debian and Alpine.
- Persistent bootloader or partition changes.
- U-Boot port.
- Desktop/display/touch/GPU/audio/camera bring-up.
- Any flashable image or device-write procedure before the read-only hardware audit and recovery plan pass.

## Safety boundary

CI builds and inspects artifacts only. No workflow may invoke ADB/Fastboot, partitioning, flashing, bootloader unlocking, persistent boot changes or device reboot commands.
