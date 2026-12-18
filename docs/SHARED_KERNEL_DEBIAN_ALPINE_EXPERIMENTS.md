# Shared kernel and Debian/Alpine experiments

Status: architecture decision. Debian and Alpine are independent userspace experiments for the same Realme Pad. Only one Linux distribution will eventually be selected for device installation/boot at a time. This is not a dual-Linux installation plan.

## Decision

- Keep one canonical Realme Pad kernel source branch and build pipeline in `nandesh619/android_kernel_realme_server`, branch `aerix-docker`.
- Do not create Debian-specific and Alpine-specific kernel forks or duplicate kernel CI pipelines.
- Keep Debian and Alpine root filesystems, initramfs integration, service configuration and validation independent in this repository.
- Keep both distributions experimental until the same device-level test matrix has been completed.
- Android remains the preserved recovery/default system while Linux boot research is ongoing.

## Canonical kernel baseline

- Repository: https://github.com/nandesh619/android_kernel_realme_server
- Branch: `aerix-docker`
- Audited commit: `016e700917a45f63e10f94cc2885e975f52d2f76`
- Kernel release: `4.14.311-g016e700917a4`
- Canonical CI: `.github/workflows/aerix-docker-kernel.yml` in the kernel repository.
- Existing successful artifact: workflow run `49743377319`, artifact `16973971425`.

The kernel repository owns kernel source changes, config fragments, compilation, DTB output and kernel artifact checksums. AERIX userspace workflows must consume a specific audited kernel artifact/commit reference; they must not silently clone a different kernel tree or build from a moving branch.

The existing artifact is a diagnostic/build artifact, not a validated flashable image. Reuse it for offline inspection and compatibility tests only until the boot chain, active DTB/overlay, memory handoff and recovery path are verified.

## Distribution tracks

### Debian ARM64 experiment

- Debian ARM64 root filesystem.
- glibc userspace.
- APT/dpkg package management.
- systemd as the intended init/service manager.
- Independent Debian initramfs, boot arguments, networking, firmware and service integration.
- Docker/container runtime support must be tested on the actual Debian boot, not inferred from Android.

### Alpine ARM64 experiment

- Alpine ARM64 root filesystem.
- musl userspace.
- APK package management.
- OpenRC as the intended init/service manager.
- Independent Alpine initramfs, boot arguments, networking, firmware and service integration.
- Docker/container runtime support must be tested on the actual Alpine boot, not inferred from Android.

Do not assume binaries, packages, service definitions or initramfs hooks are interchangeable between the distributions. In particular, glibc and musl compatibility must be evaluated for each application.

## Shared hardware layer

Both tracks may consume the same audited hardware evidence and compatible kernel build:

- Realme Pad RMP2102/RMP6768, MediaTek MT6768, ARM64.
- Kernel source and validated kernel config.
- Device-tree source and separately identified base DTB/DTBO artifacts.
- MMC/SD controller and removable-card evidence.
- USB gadget/RNDIS and recovery research.
- Bootloader, memory-map and reserved-memory evidence.

A shared kernel is a candidate, not an automatic compatibility guarantee. If a distribution exposes a missing kernel requirement, first evaluate a shared kernel config/source change and rebuild the canonical kernel pipeline. Split kernels only if a demonstrated technical requirement makes one kernel unsuitable for the other track.

## Test and selection policy

Run the same tests independently for Debian and Alpine:

1. Boot and recovery reliability.
2. SD-card detection, mount stability and filesystem integrity.
3. USB RNDIS/SSH management.
4. Wi-Fi and firmware availability.
5. RAM use, CPU thermals and charging behaviour.
6. cgroups, namespaces and OverlayFS.
7. Docker daemon startup and storage.
8. Docker bridge, veth, NAT, DNS and published ports.
9. Media stack compatibility and sustained operation.
10. Updates, rollback and recovery after failed updates.

Record measured results, kernel commit, rootfs release, initramfs hash and test logs for each run. Do not choose a winner based only on rootfs size or a successful shell boot.

## Device installation policy

- Do not install both Linux distributions on the tablet.
- Do not create a Linux dual-boot menu between Debian and Alpine.
- During experiments, keep each rootfs as a separate build artifact; use separate test media or a controlled replacement procedure only after boot/recovery is proven.
- No partition writes, bootloader changes, flashing or persistent boot changes are authorized by this decision.
- Android remains the recovery/default path until a reversible Linux boot path has been demonstrated.

## Current blockers

Gate A read-only device capture and Gate B offline artifact audit remain prerequisites. See:

- [Realme Pad Gate A read-only capture](REALME_PAD_GATE_A_READONLY_CAPTURE.md)
- [SD Boot feasibility and next gates](SD_BOOT_FEASIBILITY_AND_NEXT_GATES.md)
