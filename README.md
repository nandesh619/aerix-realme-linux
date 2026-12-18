# AERIX Realme Linux

Experimental Linux bring-up and server platform for the Realme Pad (RMP2102 / RMP6768, MediaTek MT6768, ARM64).

## Active development

The current AERIX integration work is maintained on the [integration/aerix-sdboot](https://github.com/nandesh619/aerix-realme-linux/tree/integration/aerix-sdboot) branch. Use that branch for the current architecture, documentation and independent Debian/Alpine rootfs experiments.

This default branch is retained as the repository landing page. Older ArrowOS-based combined kernel/rootfs workflows have been removed. Kernel compilation belongs in the separate [AERIX kernel repository](https://github.com/nandesh619/android_kernel_realme_server), branch aerix-docker.

## Project architecture

- One shared candidate kernel, built and tracked in the kernel repository.
- Debian ARM64 and Alpine ARM64 are alternative userspace experiments, not simultaneous installations.
- Linux boot from microSD remains unproven on the Realme Pad.
- Android remains the preserved recovery/default system during bring-up.
- Rootfs archives and kernel outputs are diagnostic artifacts, not flashable images.

## Safety

Do not flash generated artifacts or modify device partitions until the live device-tree, DTB/DTBO selection, bootloader handoff, microSD support and a tested Android recovery route have been verified.

See the [active integration branch](https://github.com/nandesh619/aerix-realme-linux/tree/integration/aerix-sdboot) for the current bring-up gates and read-only hardware capture procedure.
