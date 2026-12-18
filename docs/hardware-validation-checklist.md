# Realme Pad hardware validation checklist (read-only first)

Run only when the Realme Pad is physically available and Android is booted.

## Identity and current boot baseline
- Record model, product/device, board and platform properties.
- Record `uname -a`, `/proc/cmdline`, slot suffix and verified-boot properties.
- Save `/proc/device-tree/model`, `/proc/device-tree/compatible` and
  `/sys/firmware/fdt` where readable.
- Record the current boot, vendor_boot, dtbo and vbmeta partition names and
  sizes. Dump current boot/vbmeta read-only and calculate SHA-256.
- Do not write partitions or reboot during this audit.

## USB host and peripherals
- Record MediaTek USB platform devices, driver symlinks and USB PHY status.
- Capture `dmesg` USB/OTG/PHY messages before and after connecting the powered hub.
- Test the RTL8152 Ethernet adapter and record interface creation, link state,
  DHCP and routing.
- Test the externally powered HDD; record USB enumeration, block device,
  filesystem type, mount options and sustained read-only access.
- Confirm the tablet continues charging through the hub's PD input.
- Do not run filesystem repair or write tests during initial validation.

## Container prerequisites
- Record `/proc/config.gz` where available and compare required symbols with
  the Build 2 artifact config.
- Verify UTS, IPC, PID, user and network namespace creation.
- Verify cgroup v1 and cgroup v2 mounts in a disposable mount namespace.
- Verify pids and device cgroup controllers and OverlayFS on the intended
  ext4 storage.
- Keep SELinux enforcing initially; capture AVC denials rather than disabling
  SELinux as the first troubleshooting step.

## Decision gate
Only after the read-only report is reviewed should a separate reversible boot
experiment be planned. Keep the original boot image and verified recovery route.
No artifact from this repository is approved for flashing merely because CI passes.
