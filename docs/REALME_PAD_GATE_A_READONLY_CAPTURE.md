# Gate A — Realme Pad read-only hardware capture

Purpose: collect the minimum live evidence needed to assess a reversible Linux-on-microSD boot path for the Realme Pad RMP2102 / RMP6768.

## Safety

- Run these commands on the Realme Pad itself from a root shell.
- This is a read-only capture. It does not write boot partitions, change settings, mount filesystems, repartition storage, or flash anything.
- Do not run commands that dump NVRAM, NVDATA, modem data, keys, or partition contents.
- Review the output before sharing. Redact serial numbers, SD card CID, MAC addresses, IMEI, Android ID, Wi-Fi identifiers, and any personal paths.

## Capture commands

Run:

```sh
su

echo "===== DEVICE / KERNEL ====="
getprop ro.product.model
getprop ro.product.device
getprop ro.board.platform
uname -a

echo "===== BOOT ARGUMENTS ====="
cat /proc/cmdline
if [ -r /proc/bootconfig ]; then cat /proc/bootconfig; fi

echo "===== MEMORY ====="
grep -E '^(MemTotal|MemAvailable|CmaTotal|CmaFree|Reserved):' /proc/meminfo

echo "===== BLOCK DEVICE INVENTORY (NAMES/SIZES ONLY) ====="
cat /proc/partitions
ls -l /dev/block/by-name 2>/dev/null

echo "===== MMC HOSTS ====="
ls -la /sys/class/mmc_host 2>/dev/null
for h in /sys/class/mmc_host/*; do
  [ -e "$h" ] || continue
  echo "--- $h"
  ls -la "$h" 2>/dev/null
done

echo "===== MMC BLOCK DEVICE ATTRIBUTES (NO CID) ====="
for d in /sys/block/mmcblk*; do
  [ -e "$d" ] || continue
  echo "--- $d"
  for f in device/type device/name device/manfid device/oemid; do
    [ -r "$d/$f" ] && { printf '%s=' "$f"; cat "$d/$f"; }
  done
done

echo "===== LIVE DEVICE-TREE RELEVANT NODE NAMES ====="
DT=/sys/firmware/devicetree/base
if [ -d "$DT" ]; then
  find "$DT" -maxdepth 6 -type d 2>/dev/null |
    grep -Ei '(^|/)(chosen|memory(@[^/]*)?|reserved-memory|.*mmc.*|.*sdhci.*|.*usb.*)(/|$)' |
    head -200
else
  echo "Live device tree not exposed at $DT"
fi

echo "===== DEVICE-TREE RELEVANT PROPERTY NAMES ====="
if [ -d "$DT" ]; then
  find "$DT" -maxdepth 6 -type f 2>/dev/null |
    grep -Ei '/(compatible|status|reg|ranges|memory-region|no-mmc|no-sdio|host_function|cd-gpios|bus-width|non-removable)$' |
    head -250
fi

echo "===== USB GADGET / CONFIGFS STATE ====="
ls -la /sys/class/udc 2>/dev/null
ls -la /sys/kernel/config/usb_gadget 2>/dev/null

echo "===== PSTORE AVAILABILITY (FILENAMES ONLY) ====="
ls -la /sys/fs/pstore 2>/dev/null

echo "===== RELEVANT MOUNTS ====="
mount | grep -E ' /(system|vendor|product|odm|metadata|data|mnt|storage)( |/)| type (ext4|f2fs|vfat|exfat) '

echo "===== END ====="
```

If a command is missing or a path does not exist, leave that output as-is; do not install tools or change the device to make the capture work.

## What this capture can establish

- The live kernel and boot arguments.
- The currently visible partition-name inventory, without reading partition contents.
- Which MMC hosts and block devices the running Android kernel exposes.
- Whether the live device tree is exposed and where relevant MMC, USB, memory, and reserved-memory nodes are located.
- Whether USB gadget and pstore interfaces are exposed.

## What it cannot establish by itself

- The exact LK boot-image format or whether LK can launch a custom Linux image.
- The exact DTBO selected by LK, unless the live tree can be reliably matched to the vendor DTBO set.
- The bootloader's full memory handoff map.
- That SD insertion/removal triggers a boot choice or Android fallback.
- That Alpine or Docker works on the tablet.

Do not infer those capabilities from this capture. Use it to decide which source/artifact comparisons are needed next.
