# Gate B — Offline artifact and build-pipeline audit

Status: repository/source review only. No Realme Pad was accessed. No boot image, partition, bootloader, or device configuration was modified. No rootfs workflow execution is claimed by this audit.

## Purpose

Complete the parts of Gate B that do not require live tablet output. Establish what the current repositories can prove, identify gaps, and define the next offline validation tasks. Gate B does not authorize flashing or persistent boot-chain changes.

## Audited baselines

### AERIX userspace repository

- Repository: `nandesh619/aerix-realme-linux`
- Branch reviewed: `integration/aerix-sdboot`
- Rootfs builders:
  - `scripts/build-debian-rootfs.sh`
  - `scripts/build-alpine-rootfs.sh`
- Workflows:
  - `.github/workflows/debian-rootfs.yml`
  - `.github/workflows/rootfs.yml`

### Kernel repository

- Repository: `nandesh619/android_kernel_realme_server`
- Branch reviewed: `aerix-docker`
- Kernel baseline: `016e700917a45f63e10f94cc2885e975f52d2f76`
- Workflow: `.github/workflows/aerix-docker-kernel.yml`
- Config verifier: `scripts/aerix/verify-docker-config.sh`

## Findings

### 1. Kernel build and config validation

The kernel workflow:
- Starts from `RMP6768_defconfig`.
- Merges the Balanced and Docker config fragments.
- Runs `olddefconfig` and the Docker config verifier.
- Builds ARM64 using the pinned-family Android Clang/GCC toolchains.
- Packages kernel/config/DTB diagnostics and checksums.

The verifier requires the major container primitives and networking features, including namespaces, cgroups, OverlayFS, ext4, veth, bridge, netfilter/NAT, nftables and SELinux boot parameters. This is useful config-level evidence, not runtime proof.

Remaining offline checks:
- Confirm MMC host, MMC block, ext4, initramfs and USB gadget/RNDIS dependencies are built-in (`=y`) where needed before the SD root can be mounted.
- Identify whether any required driver is modular and, if so, whether it can be loaded before rootfs handoff.
- Record the exact active DTB/DTBO candidates and their hashes. Do not assume the packaged DTB is the tablet's active DTB.
- Inspect the final config and build artifact from the pinned successful run rather than relying only on current branch source.

### 2. Debian rootfs builder

The Debian script builds a Debian Trixie ARM64 minbase rootfs with debootstrap, uses QEMU/binfmt for the foreign second stage, installs systemd and basic administration/network/storage packages, then archives the userspace.

Important limits:
- It produces a generic rootfs archive, not a bootable image.
- It does not create a device-specific initramfs, boot arguments, DTB/DTBO, SD partition layout or recovery mechanism.
- It removes machine identity and SSH host keys intentionally; first-boot provisioning must regenerate them.
- The script deletes its work and output directories at startup. Keep these paths constrained to dedicated build directories and add defensive path checks before treating this script as a general-purpose local tool.
- The intended systemd boot and service behaviour on this 4.14 kernel remains untested.

### 3. Alpine rootfs builder

The Alpine script downloads the current ARM64 minirootfs archive from the selected release branch, adds generic AERIX directories and documentation, then creates a tar archive and checksum.

Important limits:
- It produces a generic minirootfs archive, not a bootable image.
- It does not install or configure a complete device-specific initramfs, OpenRC service set, USB management path, Wi-Fi firmware or Docker stack.
- The selected minirootfs is discovered from the release directory rather than pinned to a specific version and checksum in source. The downloaded input checksum is recorded in the artifact, but builds may differ over time.
- The script deletes its work and output directories at startup. Keep these paths constrained to dedicated build directories and add defensive path checks before treating this script as a general-purpose local tool.

### 4. CI coverage

Both rootfs workflows are manually dispatched and upload build outputs. Their current contents do not include a post-build archive integrity test, rootfs layout assertions, init/service checks, or comparison metadata.

A successful workflow run would prove only that the archive was built and uploaded. It would not prove that the Realme Pad can boot it.

## Offline validation work to complete

1. Validate rootfs archive integrity and inspect archive contents without extracting over a live system.
2. Check required top-level directories, package database presence, init system files and expected mount points.
3. Add a manifest containing exact distro release, architecture, builder revision, input versions and SHA-256.
4. Pin the Alpine minirootfs input to a resolved release filename and verify its published checksum where available.
5. Add defensive checks to both builders so empty, root, or unexpected output paths cannot be removed by the startup cleanup.
6. Audit the final kernel config for early-boot MMC, ext4, initramfs and USB RNDIS dependencies.
7. Draft a minimal initramfs design with:
   - console and emergency diagnostics;
   - SD discovery with a bounded wait;
   - root partition selection by PARTUUID (never a guessed mmc device number);
   - filesystem check policy suitable for first tests;
   - a controlled mount and root handoff;
   - a clear failure shell/log path.
8. Keep Debian and Alpine initramfs hooks separate where their init/userspace assumptions differ.

## Runtime tests that remain blocked by device evidence

These cannot be claimed from source inspection or Android Docker results:
- Realme Pad LK custom-image loading and reversible boot method.
- Active DTB/DTBO identity and memory/reserved-memory handoff.
- SD card detection at Linux boot and stable rootfs mounting.
- USB RNDIS/SSH from either Linux distribution.
- Wi-Fi and firmware.
- cgroups, namespaces, OverlayFS and Docker daemon operation under Debian or Alpine.
- Docker bridge, veth, NAT, DNS and published ports under either distribution.
- Reliable Android recovery after a failed Linux test.

## Safety boundary

Until Gate A evidence and the offline artifact checks are reviewed:
- Do not flash kernel, boot, vendor_boot, DTB or DTBO images.
- Do not write GPT or other partitions.
- Do not add U-Boot or alter LK.
- Do not claim automatic Android fallback on SD removal or root mount failure.
- Keep Android as the preserved recovery/default path.

## Exit criteria for Gate B

Gate B can be marked complete only when the pinned kernel artifact and both rootfs artifacts have reproducible manifests/checksums, archive/layout checks pass, early-boot kernel dependencies are accounted for, and a reviewed initramfs design is available. Passing Gate B still does not authorize a device boot test; Gate A and an independently established recovery method remain prerequisites.


## Implementation update — 2026-12-19

The following offline improvements have now been committed on `integration/aerix-sdboot`:

- Both rootfs builders reject unexpected cleanup targets before deleting their dedicated work/output directories.
- Debian and Alpine rootfs manifests now record distribution/release and build provenance. Alpine also records the exact resolved minirootfs filename and its SHA-256 in the manifest.
- Added `scripts/validate-rootfs-archive.sh` to check archive paths, extract into a temporary directory, and assert essential distro files and AERIX mount-point directories.
- Both rootfs workflows now run archive validation and `sha256sum -c` before artifact upload.
- The kernel config verifier now checks built-in initramfs/gzip, MediaTek MMC, ext4, devtmpfs, and USB RNDIS/configfs prerequisites in addition to the Docker feature set.
- Enabled `CONFIG_DEVTMPFS_MOUNT=y` in the shared Docker kernel config fragment so the kernel can mount devtmpfs at /dev after rootfs mount.

### Early-boot config evidence

The reviewed RMP6768 defconfig already enables `CONFIG_BLK_DEV_INITRD=y`, `CONFIG_RD_GZIP=y`, `CONFIG_MMC=y`, `CONFIG_MMC_BLOCK=y`, `CONFIG_MMC_MTK_PRO=y`, `CONFIG_EXT4_FS=y`, `CONFIG_USB_GADGET=y`, `CONFIG_USB_F_RNDIS=y`, `CONFIG_USB_CONFIGFS=y` and `CONFIG_USB_CONFIGFS_RNDIS=y`. The Docker fragment enables `CONFIG_DEVTMPFS=y`; the latest change also enables `CONFIG_DEVTMPFS_MOUNT=y`.

This is source/config evidence. The next kernel CI run must prove that Kconfig resolves these symbols as requested and the build succeeds. It still does not prove the live SD slot, bootloader handoff, or a Linux boot on the tablet.

### Validation status

- Repository edits: committed; see Git history for exact commit SHAs.
- Kernel CI: a new push-triggered run was observed in progress (run ID `50400562511`) after the config verifier and fragment changes. Its final result has not yet been checked.
- Debian and Alpine rootfs CI: validation steps are now defined, but no new rootfs workflow run is claimed here.
- Device-dependent Gate A: still pending.
- No flashing, partition writes, LK/U-Boot changes, or device access occurred.
