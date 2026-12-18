# Architecture decision record

## Selected
- Downstream Realme 4.14 kernel as first baseline.
- Alpine ARM64 userspace, OpenRC, headless.
- microSD root filesystem target.
- USB RNDIS + SSH as first management path.
- Native services before considering containers.

## Device-tree status
- The kernel tree's `mt6768.dts` is the SoC base device tree.
- `oppo8786.dts`, `oppo8786_wlan.dts`, and `oppo8786_21697.dts`
  begin with `/plugin/;` and are overlays, not independent full device trees.
- The kernel Makefile emits these as DTBO outputs. CI stores base DTBs and
  DTBO overlays in separate directories so they cannot be mistaken for one another.
- All three overlays currently set the SCP shared-memory reservation to 13 MiB
  and include Android/Oppo-specific peripheral and display configuration.
- The exact overlay for the user's Realme Pad has not been identified. Do not
  select or apply one based only on the RMP6768 codename.
- The base tree's chosen bootargs include Android/vendor-oriented values such as
  `root=/dev/ram` and `firmware_class.path=/vendor/firmware`. A Linux boot
  command line and firmware strategy still need to be designed and validated.
- Android BoardConfig boot-image offsets describe Android image packaging;
  they are not validated Linux boot parameters.

## Deferred
- Mainline Linux 6.x and U-Boot port.
- Desktop/display/touch/GPU/audio/camera.
- Docker.
- Wi-Fi until firmware and MediaTek userspace startup are understood.

## Rationale
This minimizes simultaneous unknowns and uses the Redmi 9 MT6768-family downstream
port as a reference. Redmi 9 boot images, DTBs, offsets, memory maps and peripheral
configuration are not assumed reusable on the Realme Pad.

## Non-negotiable safety boundary
CI builds and inspects artifacts only. No workflow may invoke ADB, Fastboot,
partitioning, flashing, bootloader unlocking, or device reboot commands.
