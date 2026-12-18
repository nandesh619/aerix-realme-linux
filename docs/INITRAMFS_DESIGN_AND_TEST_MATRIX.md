# AERIX initramfs architecture and first-boot test plan

Status: design only. This document does not define a flashable image or authorize device writes.

## Goals

Build a small, auditable early-userspace image that can:

1. Start with the existing MT6768 kernel and a verified device tree.
2. Mount the kernel-provided devtmpfs, procfs and sysfs.
3. Discover the removable microSD without assuming an mmc device number.
4. Select a root partition by an explicitly configured PARTUUID.
5. Wait for card discovery only for a bounded interval.
6. Mount the selected root filesystem and hand off using switch_root.
7. Provide useful console diagnostics and an emergency shell if discovery or mounting fails.

The initramfs must not assume that a failure automatically returns to Android. That depends on the LK/boot-chain behaviour and must be established separately.

## Architecture

```text
Kernel entry
  |
/init (static BusyBox shell)
  |
mount devtmpfs, proc, sysfs
  |
start minimal device-event handling (mdev or distro-independent helper)
  |
wait for configured root PARTUUID (bounded timeout)
  |
verify block device and filesystem type
  |
mount root read-only for first validation
  |
check expected rootfs marker and init executable
  |
handoff with switch_root
  |
Debian systemd OR Alpine OpenRC
```

Debian and Alpine remain separate rootfs experiments. The early boot design should be shared only where the interfaces are genuinely common. Distribution-specific initramfs hooks, firmware handling and final init configuration must remain separate.

## Kernel prerequisites

The following must be confirmed in the exact final kernel config and build artifact, not merely in a fragment:

- ARM64 kernel and correct board/device-tree handoff.
- `CONFIG_BLK_DEV_INITRD=y` and gzip decompression support.
- MMC core, MMC block and the Realme Pad removable-card host driver built in.
- ext4 built in for an ext4 root partition.
- devtmpfs and devtmpfs auto-mount support.
- Any required regulator, pinctrl, GPIO and card-detect drivers built in before root mount.
- Serial/early console or another verified diagnostic console.
- USB gadget/RNDIS support if USB shell access is part of the first test.

If any required SD or storage dependency is modular, the initramfs must include the exact module and dependency closure and load it before waiting for the card. The preferred first prototype is built-in storage support to reduce moving parts.

## Root partition selection

- Configure a single expected root PARTUUID in the initramfs build metadata.
- Never hardcode `/dev/mmcblk0pN` or assume the removable card has a stable mmc index.
- Do not identify a root partition by filesystem label alone.
- Do not embed a real PARTUUID until Gate A identifies the test card and the user confirms the intended partition.
- Verify that the resolved block device is a partition and that the filesystem type is the expected type.
- Keep the first test root mount read-only. A later controlled writable test needs a separate approval and clean filesystem evidence.

Device discovery options to evaluate:
1. Use a small initramfs helper that scans sysfs block-device uevent data for the exact PARTUUID.
2. Alternatively include a minimal device manager that creates stable `/dev/disk/by-partuuid` links and wait for the exact link.

Do not rely on the symlink existing unless the chosen device manager and its coldplug behaviour are actually included and tested.

## Failure behaviour

On any failure, print a distinct reason to the console and preserve diagnostics:

- No MMC host or no card detected.
- Card detected but target PARTUUID not found before timeout.
- PARTUUID resolves to an unexpected device or filesystem.
- Root filesystem mount fails.
- Expected init file or rootfs marker is missing.
- switch_root fails.

Then enter an emergency shell if the initramfs contains a working shell. If no console is available, preserve a clear kernel log path and stop rather than entering a silent reboot loop.

Do not add automatic reboot loops. Do not claim Android fallback. The actual LK behaviour after kernel panic, initramfs exit or watchdog reset must be investigated separately.

## Rootfs handoff checks

Before handoff, verify:

- `/sbin/init` exists and is executable (or the exact distro-supported init path).
- `/etc/os-release` exists and identifies the intended distribution.
- The root filesystem has the expected marker file created by the build pipeline.
- The target root mount is the expected filesystem and PARTUUID.
- Required mountpoints such as `/dev`, `/proc`, `/sys` and `/run` can be moved or mounted correctly for the new root.

Do not start systemd or OpenRC inside the initramfs. The initramfs performs discovery and handoff only.

## First-boot test stages

### Stage 0 — offline test

- Build initramfs as a separate artifact.
- Validate archive paths and contents.
- Confirm `/init` is executable and BusyBox is the intended ARM64 binary.
- Run shell syntax checks and static checks on the init script.
- Record SHA-256 for the initramfs, kernel and DTB candidates.
- Confirm the exact root PARTUUID is a build-time input, not guessed or defaulted.

### Stage 1 — no-card / invalid-card negative tests

Use an emulator or test harness where possible:
- no matching PARTUUID;
- card discovery timeout;
- wrong filesystem type;
- missing init executable;
- mount failure.

Every case must end with a clear diagnostic and no reboot loop.

### Stage 2 — device boot proof

Only after Gate A and Gate B pass and a separately verified reversible boot method exists:
- use a non-persistent boot method if the device supports one;
- test the minimal initramfs first, without a production rootfs;
- confirm console output and bounded discovery behaviour;
- do not alter LK, GPT, NVRAM, NVDATA or persistent boot partitions.

### Stage 3 — distribution rootfs

Test Debian and Alpine independently, each with its own rootfs and recorded artifact hashes. First success is a shell reachable through the verified console or USB RNDIS path. Do not add Docker or media services to the first boot.

## Acceptance criteria

A prototype is ready for a controlled device test only when:

- Gate A identifies the live removable SD controller and relevant active device-tree configuration.
- Kernel CI succeeds and the artifact's config proves all early-boot dependencies are built in or explicitly packaged.
- The initramfs passes archive, syntax and negative-path tests.
- The root PARTUUID is confirmed from the actual test card.
- A recovery method independent of the experimental boot path is established.
- No unresolved memory-map, DTB/DTBO or boot-image-header assumptions remain.

Passing these criteria permits planning a reversible boot test; it does not itself prove Android fallback or authorize persistent flashing.
