# Architecture decision record

## Selected
- Downstream Realme 4.14 kernel as first baseline.
- Alpine ARM64 userspace, OpenRC, headless.
- microSD root filesystem target.
- USB RNDIS + SSH as first management path.
- Native services before considering containers.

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
