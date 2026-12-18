# AERIX Build 2 engineering notes

## Build 1 audit

The downloaded kernel artifact passed its embedded SHA256SUMS checks. It
identifies as Linux 4.14.311-g64480dba741e, built with Ubuntu Clang 14.0.0.
Its config already includes MediaTek USB host/OTG, USB mass storage, USB
networking, RTL8152, OverlayFS, bridge/veth, netfilter/NAT, Binder and SELinux.

Container gaps found in the actual saved config:
- CONFIG_USER_NS disabled
- CONFIG_CGROUP_PIDS disabled
- CONFIG_CGROUP_DEVICE disabled
- CONFIG_BLK_CGROUP disabled
- IPC namespace disabled because the base defconfig does not enable its Kconfig providers.
  In this 4.14 tree, CONFIG_IPC_NS depends on CONFIG_SYSVIPC or
  CONFIG_POSIX_MQUEUE; Build 3 enables both providers before IPC_NS and verifies
  all three survive olddefconfig.
- cgroup namespace has no separate Kconfig toggle in this source; the namespace implementation is present in kernel/cgroup/namespace.c and needs runtime verification

Build 2 explicitly requests these options and fails closed if olddefconfig
cannot retain them. This avoids silently shipping a kernel missing requested
container prerequisites.

## Compiler

Build 2 pins the AOSP Android Clang r487747 prebuilt at Gitiles commit
8dc118862d85fa5a889fbd777fdcb53e89251776. This is the Clang 17.0.0 / r487747
toolchain family recorded in the saved known-working kernel. The build records
clang --version. Compiler matching improves reproducibility but does not prove
ABI or boot compatibility.

## USB and storage

The saved config has MediaTek-specific USB host/OTG drivers, USB_STORAGE,
USB_USBNET and USB_RTL8152. Generic xHCI is disabled. Do not enable xHCI by
assumption: the tablet uses a MediaTek-specific controller. The powered hub,
externally powered HDD and Ethernet adapter still require physical enumeration,
power-delivery and mount tests.

## Device tree

Multiple DTBs/DTBOs exist; filenames do not prove which overlay matches the
exact RMP6768 variant. Keep them as inspection artifacts. At the next hardware
session collect a fresh read-only /sys/firmware/fdt, /proc/device-tree/compatible,
boot properties, and current boot/vbmeta metadata before selecting a tree.

## cgroup v2

Linux 4.14 does not use a CONFIG_CGROUP2 Kconfig toggle. cgroup v2 is exposed
as a runtime cgroup2 filesystem when cgroup support is present. Verify runtime
mounting and controller availability on-device; CONFIG_CGROUPS=y alone does
not prove all container runtime requirements.

## Safety gates

- These workflows do not assemble a boot image.
- No ADB/Fastboot command, partition write, reboot, or bootloader change runs.
- Do not flash or fastboot-boot the Build 2 kernel artifact.
- A fresh read-only boot partition dump and verified recovery route are required
  before any boot experiment.
- Keep SELinux enabled; test policy compatibility instead of disabling it as
  a blanket Docker workaround.
