#!/usr/bin/env bash
set -euo pipefail

DEBIAN_ARCHIVE="${1:-}"
ALPINE_ARCHIVE="${2:-}"
OUT_DIR="${3:-dist}"
WORK="${RUNNER_TEMP:-/tmp}/aerix-debian-initramfs"

[[ -n "$DEBIAN_ARCHIVE" && -s "$DEBIAN_ARCHIVE" ]] || { echo "Usage: $0 <debian-rootfs.tar.gz> <alpine-rootfs.tar.gz> [output-dir]" >&2; exit 2; }
[[ -n "$ALPINE_ARCHIVE" && -s "$ALPINE_ARCHIVE" ]] || { echo "Missing Alpine helper rootfs archive (used only for static ARM64 BusyBox)." >&2; exit 2; }
[[ "$OUT_DIR" != "/" && "$OUT_DIR" != "." ]] || { echo "Unsafe output directory" >&2; exit 2; }
for cmd in tar cpio gzip find readelf; do command -v "$cmd" >/dev/null || { echo "Missing command: $cmd" >&2; exit 1; }; done

rm -rf -- "$WORK"
mkdir -p "$WORK/root" "$WORK/helper" "$OUT_DIR"
tar -xzf "$DEBIAN_ARCHIVE" -C "$WORK/root" --exclude="./dev/*" --exclude="dev/*"
mkdir -p "$WORK/root/dev"
tar -xzf "$ALPINE_ARCHIVE" -C "$WORK/helper" --exclude="./dev/*" --exclude="dev/*"
mkdir -p "$WORK/helper/dev"

ROOT="$WORK/root"
HELPER="$WORK/helper"
[[ -x "$HELPER/bin/busybox" ]] || { echo "Alpine helper archive has no executable /bin/busybox" >&2; exit 1; }
# The initramfs has no libc or dynamic loader; BusyBox must be fully static.
if readelf -l "$HELPER/bin/busybox" | grep -q "INTERP"; then
  echo "Alpine BusyBox is dynamically linked; refusing to build an incomplete initramfs." >&2
  exit 1
fi
for applet in cat grep sed head mkdir mount switch_root sleep; do
  "$HELPER/bin/busybox" --list | grep -qx "$applet" || {
    echo "Alpine BusyBox is missing required applet: $applet" >&2; exit 1;
  }
done
[[ -x "$ROOT/usr/lib/systemd/systemd" ]] || { echo "Debian rootfs has no ARM64 systemd binary" >&2; exit 1; }
grep -q '^ID=debian' "$ROOT/etc/os-release" || { echo "Input is not a Debian rootfs" >&2; exit 1; }

# The rootfs uses usrmerge (/sbin -> usr/sbin). Supply the standard init entry point.
if [[ ! -e "$ROOT/usr/sbin/init" ]]; then
  ln -s ../lib/systemd/systemd "$ROOT/usr/sbin/init"
fi
printf 'AERIX_DEBIAN_ARM64\n' > "$ROOT/etc/aerix-rootfs"

# Build a minimal initramfs: static ARM64 BusyBox plus /init only.
mkdir -p "$WORK/initramfs/bin" "$WORK/initramfs/dev" "$WORK/initramfs/proc" "$WORK/initramfs/sys" "$WORK/initramfs/newroot"
install -m 0755 "$HELPER/bin/busybox" "$WORK/initramfs/bin/busybox"
ln -s busybox "$WORK/initramfs/bin/sh"
for applet in cat grep sed head mkdir; do ln -s busybox "$WORK/initramfs/bin/$applet"; done

cat > "$WORK/initramfs/init" <<'INIT'
#!/bin/busybox sh
BB=/bin/busybox
PATH=/sbin:/bin:/usr/sbin:/usr/bin
export PATH

fail() {
  echo "AERIX Debian initramfs: ERROR: $*" >/dev/console 2>/dev/null || echo "AERIX Debian initramfs: ERROR: $*"
  echo "Emergency shell. No automatic reboot or Android fallback is assumed."
  exec "$BB" sh
}

mkdir -p /dev /proc /sys /newroot
"$BB" mount -t devtmpfs devtmpfs /dev 2>/dev/null || fail "cannot mount devtmpfs"
"$BB" mount -t proc proc /proc 2>/dev/null || fail "cannot mount proc"
"$BB" mount -t sysfs sysfs /sys 2>/dev/null || fail "cannot mount sysfs"

ROOT_PARTUUID=""
WAIT_SECONDS=30
for arg in $(cat /proc/cmdline); do
  case "$arg" in
    aerix.root=*) ROOT_PARTUUID="${arg#aerix.root=}" ;;
    aerix.wait=*) WAIT_SECONDS="${arg#aerix.wait=}" ;;
  esac
done
[ -n "$ROOT_PARTUUID" ] || fail "missing aerix.root=<confirmed-PARTUUID>"
case "$WAIT_SECONDS" in ''|*[!0-9]*) fail "aerix.wait must be an integer" ;; esac
[ "$WAIT_SECONDS" -ge 1 ] && [ "$WAIT_SECONDS" -le 120 ] || fail "aerix.wait must be 1..120 seconds"

ROOT_DEV=""
COUNT=0
while [ "$COUNT" -lt "$WAIT_SECONDS" ]; do
  for UEVENT in /sys/class/block/*/uevent; do
    [ -r "$UEVENT" ] || continue
    grep -q '^DEVTYPE=partition$' "$UEVENT" || continue
    NAME="${UEVENT%/uevent}"; NAME="${NAME##*/}"
    FOUND="$(sed -n 's/^PARTUUID=//p' "$UEVENT" | head -n 1)"
    if [ "$FOUND" = "$ROOT_PARTUUID" ] && [ -b "/dev/$NAME" ]; then ROOT_DEV="/dev/$NAME"; break; fi
  done
  [ -n "$ROOT_DEV" ] && break
  "$BB" sleep 1
  COUNT=$((COUNT + 1))
done
[ -n "$ROOT_DEV" ] || fail "PARTUUID $ROOT_PARTUUID not found after ${WAIT_SECONDS}s"

# Validate the selected volume read-only before allowing systemd to write to it.
"$BB" mount -t ext4 -o ro "$ROOT_DEV" /newroot || fail "cannot mount selected root as ext4"
[ -f /newroot/etc/aerix-rootfs ] || fail "AERIX Debian rootfs marker missing"
[ -x /newroot/usr/lib/systemd/systemd ] || fail "Debian systemd missing or not executable"
[ -x /newroot/usr/sbin/init ] || fail "Debian init entry point missing"

mkdir -p /newroot/dev /newroot/proc /newroot/sys /newroot/run
"$BB" mount -o remount,rw /newroot || fail "validated rootfs cannot be remounted writable"
"$BB" mount --move /dev /newroot/dev || fail "cannot move /dev"
"$BB" mount --move /proc /newroot/proc || fail "cannot move /proc"
"$BB" mount --move /sys /newroot/sys || fail "cannot move /sys"
exec "$BB" switch_root /newroot /sbin/init
fail "switch_root returned"
INIT
chmod 0755 "$WORK/initramfs/init"

ARCHIVE="$OUT_DIR/aerix-debian-initramfs.cpio.gz"
(
  cd "$WORK/initramfs"
  find . -print0 | LC_ALL=C sort -z | cpio --null -o --format=newc --owner=0:0
) | gzip -n -9 > "$ARCHIVE"
gzip -t "$ARCHIVE"
(cd "$OUT_DIR" && sha256sum "$(basename "$ARCHIVE")" > "$(basename "$ARCHIVE").sha256")
cat > "$OUT_DIR/debian-initramfs-manifest.txt" <<EOF
AERIX Debian Trixie ARM64 initramfs prototype
Debian rootfs: $(basename "$DEBIAN_ARCHIVE")
Static ARM64 BusyBox helper source: $(basename "$ALPINE_ARCHIVE") (BusyBox only)
Root selection: runtime kernel argument aerix.root=<confirmed-PARTUUID>
Filesystem: ext4; read-only validation followed by writable remount for systemd
Handoff: BusyBox switch_root to Debian systemd via /sbin/init
Status: offline prototype; not device-boot-tested; not flashable
EOF
echo "Built $ARCHIVE"
