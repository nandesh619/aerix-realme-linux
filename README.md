# AERIX Realme Linux

Experimental, reversible Linux bring-up project for the Realme Pad (RMP6768 / MT6768).

**Initial target:** downstream Realme 4.14 kernel + Alpine ARM64 userspace + OpenRC, headless operation, USB RNDIS/SSH, root filesystem on microSD.

> Safety: this repository builds artifacts only. It does not flash devices, modify partitions, unlock bootloaders, or run ADB/Fastboot commands. Do not use generated images on-device until the boot chain, DTB, memory map, and recovery path have been independently verified.

## Initial build choices
- Kernel: https://github.com/ArrowOS-Devices/android_kernel_realme_RMP6768
- Kernel ref: arrow-13.1 (moving branch; pin an audited commit before releases).
- Defconfig: RMP6768_defconfig
- Architecture: arm64
- Userspace: Alpine aarch64 minirootfs, OpenRC
- No desktop, Docker, boot-image repacking, or automatic flashing.

The kernel workflow is a first CI compile attempt, not a guarantee that the selected compiler matches every vendor build dependency. Keep logs and fix errors deliberately; do not silently change kernel trees or defconfigs.

## Run
1. Enable GitHub Actions if prompted.
2. Open Actions → AERIX - Build Both → Run workflow.
3. Keep kernel_ref at arrow-13.1 for the initial test; Alpine branch defaults to v3.23.
4. Inspect both job logs and download artifacts.

The rootfs output is a tar archive, not a bootable disk image. Kernel outputs are build artifacts, not a flashable package.

## Safety boundary
No workflow invokes ADB/Fastboot, writes partitions, unlocks the bootloader, or reboots a device. Mainline Linux, U-Boot, DTB selection, initramfs boot and root-on-SD are deferred until the source and live hardware audit is complete.
