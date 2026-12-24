#!/usr/bin/env bash
set -euo pipefail
DEBIAN_ARCHIVE="${1:-}"
OUT_DIR="${2:-dist}"
WORK="${RUNNER_TEMP:-/tmp}/aerix-debian-initramfs"
[[ -n "$DEBIAN_ARCHIVE" && -s "$DEBIAN_ARCHIVE" ]] || { echo "Usage: $0 <debian-rootfs.tar.gz> [output-dir]" >&2; exit 2; }
[[ "$OUT_DIR" != "/" && "$OUT_DIR" != "." ]] || { echo "Unsafe output directory" >&2; exit 2; }
for cmd in tar cpio gzip find readelf; do command -v "$cmd" >/dev/null || { echo "Missing command: $cmd" >&2; exit 1; }; done
rm -rf -- "$WORK"
mkdir -p "$WORK/root" "$OUT_DIR"
tar -xzf "$DEBIAN_ARCHIVE" -C "$WORK/root" --exclude="./dev/*" --exclude="dev/*"
mkdir -p "$WORK/root/dev"
ROOT="$WORK/root"
[[ -x "$ROOT/bin/busybox" ]] || { echo "Debian rootfs has no executable /bin/busybox; install busybox-static:arm64." >&2; exit 1; }
if readelf -l "$ROOT/bin/busybox" | grep -q "INTERP"; then
  echo "Debian BusyBox is dynamically linked; refusing to build an incomplete initramfs." >&2
  exit 1
fi
for applet in cat grep sed head mkdir mount umount switch_root sleep ln ip telnetd udhcpd touch; do
  "$ROOT/bin/busybox" --list | grep -qx "$applet" || { echo "Static BusyBox is missing required applet: $applet" >&2; exit 1; }
done
[[ -x "$ROOT/usr/lib/systemd/systemd" ]] || { echo "Debian rootfs has no ARM64 systemd binary" >&2; exit 1; }
grep -q '^ID=debian' "$ROOT/etc/os-release" || { echo "Input is not a Debian rootfs" >&2; exit 1; }
if [[ ! -e "$ROOT/usr/sbin/init" ]]; then ln -s ../lib/systemd/systemd "$ROOT/usr/sbin/init"; fi
printf 'AERIX_DEBIAN_ARM64\n' > "$ROOT/etc/aerix-rootfs"
# Publish the exact rootfs paired with this initramfs; the marker must exist on the SD root.
PACKED_ROOTFS="$OUT_DIR/debian-trixie-arm64-rootfs-aerix.tar.gz"
tar --numeric-owner --xattrs --acls -czf "$PACKED_ROOTFS" -C "$ROOT" .
(cd "$OUT_DIR" && sha256sum "$(basename "$PACKED_ROOTFS")" > "$(basename "$PACKED_ROOTFS").sha256")
mkdir -p "$WORK/initramfs/bin" "$WORK/initramfs/dev" "$WORK/initramfs/proc" "$WORK/initramfs/sys" "$WORK/initramfs/newroot" "$WORK/initramfs/tmp" "$WORK/initramfs/config"
install -m 0755 "$ROOT/bin/busybox" "$WORK/initramfs/bin/busybox"
ln -s busybox "$WORK/initramfs/bin/sh"
for applet in cat grep sed head mkdir ln ip telnetd udhcpd touch mount umount sleep; do ln -s busybox "$WORK/initramfs/bin/$applet"; done
cat > "$WORK/initramfs/init" <<'INIT'
#!/bin/busybox sh
BB=/bin/busybox
PATH=/sbin:/bin:/usr/sbin:/usr/bin
export PATH
log() {
  echo "AERIX: $*" >>/tmp/init.log
  echo "AERIX: $*" >/dev/kmsg 2>/dev/null
}
fail() {
  log "ERROR: $*"
  # Stay alive so the USB shell remains usable; PID 1 must never exit.
  while true; do "$BB" sleep 60; done
}
usb_debug() {
  "$BB" mount -t configfs none /config || { log "no configfs"; return 1; }
  G=/config/usb_gadget/aerix
  mkdir -p $G/strings/0x409 $G/configs/c.1 $G/functions/rndis.usb0 || { log "cannot create gadget"; return 1; }
  echo 0x1d6b >$G/idVendor
  echo 0x0104 >$G/idProduct
  echo AERIX >$G/strings/0x409/manufacturer
  echo "AERIX debug" >$G/strings/0x409/product
  # Microsoft OS descriptors let Windows pick its RNDIS driver.
  echo 1 >$G/os_desc/use
  echo 0xcd >$G/os_desc/b_vendor_code
  echo MSFT100 >$G/os_desc/qw_sign
  echo RNDIS >$G/functions/rndis.usb0/os_desc/interface.rndis/compatible_id
  echo 5162001 >$G/functions/rndis.usb0/os_desc/interface.rndis/sub_compatible_id
  "$BB" ln -s $G/functions/rndis.usb0 $G/configs/c.1/
  "$BB" ln -s $G/configs/c.1 $G/os_desc/
  UDC=""; N=0
  while [ $N -lt 15 ]; do
    for U in /sys/class/udc/*; do [ -e "$U" ] && UDC="${U##*/}"; done
    [ -n "$UDC" ] && break
    "$BB" sleep 1; N=$((N + 1))
  done
  [ -n "$UDC" ] || { log "no USB device controller"; return 1; }
  echo "$UDC" >$G/UDC || { log "cannot bind $UDC"; return 1; }
  "$BB" sleep 2
  IF=""
  for I in usb0 rndis0; do [ -e /sys/class/net/$I ] && { IF=$I; break; }; done
  [ -n "$IF" ] || { log "no USB network interface"; return 1; }
  "$BB" ip addr add 192.168.7.2/24 dev $IF
  "$BB" ip link set $IF up
  printf 'start 192.168.7.10\nend 192.168.7.20\ninterface %s\nlease_file /tmp/leases\noption subnet 255.255.255.0\n' "$IF" >/tmp/udhcpd.conf
  : >/tmp/leases
  "$BB" udhcpd /tmp/udhcpd.conf
  "$BB" telnetd -b 192.168.7.2 -l /bin/sh
  log "telnet ready on 192.168.7.2"
}
mkdir -p /dev /proc /sys /newroot
"$BB" mount -t devtmpfs devtmpfs /dev 2>/dev/null || fail "cannot mount devtmpfs"
"$BB" mount -t proc proc /proc 2>/dev/null || fail "cannot mount proc"
"$BB" mount -t sysfs sysfs /sys 2>/dev/null || fail "cannot mount sysfs"
mkdir -p /dev/pts
"$BB" mount -t devpts devpts /dev/pts || log "cannot mount devpts"
if usb_debug; then
  # Debug build: wait here until you run "touch /tmp/continue" over telnet.
  while [ ! -e /tmp/continue ]; do "$BB" sleep 1; done
else
  log "USB debug unavailable; continuing boot"
fi
# This tablet's card uses MBR, so it has no GPT PARTUUID. Identify root by marker.
ROOT_DEV=""
WAIT_SECONDS=30
COUNT=0
while [ "$COUNT" -lt "$WAIT_SECONDS" ] && [ -z "$ROOT_DEV" ]; do
  for UEVENT in /sys/class/block/*/uevent; do
    [ -r "$UEVENT" ] || continue
    grep -q '^DEVTYPE=partition$' "$UEVENT" || continue
    NAME="${UEVENT%/uevent}"; NAME="${NAME##*/}"
    DEV="/dev/$NAME"
    [ -b "$DEV" ] || continue
    if "$BB" mount -t ext4 -o ro,noload "$DEV" /newroot 2>/dev/null; then
      if [ -f /newroot/etc/aerix-rootfs ] && grep -qx 'AERIX_DEBIAN_ARM64' /newroot/etc/aerix-rootfs; then
        ROOT_DEV="$DEV"
        break
      fi
      "$BB" umount /newroot 2>/dev/null || fail "cannot unmount non-AERIX candidate $DEV"
    fi
  done
  [ -n "$ROOT_DEV" ] && break
  "$BB" sleep 1
  COUNT=$((COUNT + 1))
done
[ -n "$ROOT_DEV" ] || fail "no ext4 partition with AERIX_DEBIAN_ARM64 marker found after ${WAIT_SECONDS}s"
# The identification mount used ro,noload to avoid journal replay on candidates.
"$BB" umount /newroot || fail "cannot release read-only rootfs identification mount"
"$BB" mount -t ext4 -o rw "$ROOT_DEV" /newroot || fail "cannot mount validated AERIX rootfs writable"
[ -x /newroot/usr/lib/systemd/systemd ] || fail "Debian systemd missing or not executable"
[ -x /newroot/usr/sbin/init ] || fail "Debian init entry point missing"
mkdir -p /newroot/dev /newroot/proc /newroot/sys /newroot/run
"$BB" mount -o move /dev /newroot/dev || fail "cannot move /dev"
"$BB" mount -o move /proc /newroot/proc || fail "cannot move /proc"
"$BB" mount -o move /sys /newroot/sys || fail "cannot move /sys"
exec "$BB" switch_root /newroot /sbin/init
fail "switch_root returned"
INIT
chmod 0755 "$WORK/initramfs/init"
ARCHIVE="$OUT_DIR/aerix-debian-initramfs.cpio.gz"
( cd "$WORK/initramfs"; find . -print0 | LC_ALL=C sort -z | cpio --null -o --format=newc --owner=0:0 ) | gzip -n -9 > "$ARCHIVE"
gzip -t "$ARCHIVE"
(cd "$OUT_DIR" && sha256sum "$(basename "$ARCHIVE")" > "$(basename "$ARCHIVE").sha256")
cat > "$OUT_DIR/debian-initramfs-manifest.txt" <<EOF
AERIX Debian Trixie ARM64 initramfs prototype
Debian rootfs: $(basename "$DEBIAN_ARCHIVE")
Static ARM64 BusyBox source: Debian busybox-static package inside the rootfs
Root selection: scan block partitions; mount ext4 read-only; require /etc/aerix-rootfs marker AERIX_DEBIAN_ARM64
Partition table: supports MBR cards without GPT PARTUUID
Handoff: BusyBox switch_root to Debian systemd via /sbin/init
Status: offline prototype; not device-boot-tested; not flashable
EOF
echo "Built $ARCHIVE"
