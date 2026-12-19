#!/usr/bin/env bash
set -euo pipefail

ROOTFS_ARCHIVE="${1:-}"
OUT_DIR="${2:-dist}"
WORK="${RUNNER_TEMP:-/tmp}/aerix-alpine-initramfs"

if [[ -z "$ROOTFS_ARCHIVE" || ! -f "$ROOTFS_ARCHIVE" ]]; then
  echo "Usage: $0 <alpine-aarch64-rootfs.tar.gz> [output-dir]" >&2
  exit 2
fi
[[ "$OUT_DIR" != "/" && "$OUT_DIR" != "." ]] || { echo "Unsafe output directory" >&2; exit 2; }
for cmd in tar cpio gzip find; do command -v "$cmd" >/dev/null || { echo "Missing command: $cmd" >&2; exit 1; }; done

rm -rf -- "$WORK"
mkdir -p "$WORK/root" "$OUT_DIR"
tar -xzf "$ROOTFS_ARCHIVE" -C "$WORK/root"

ROOT="$WORK/root"
[[ -x "$ROOT/bin/busybox" ]] || { echo "Alpine rootfs has no executable /bin/busybox" >&2; exit 1; }
[[ -x "$ROOT/sbin/init" ]] || { echo "Alpine rootfs has no executable /sbin/init" >&2; exit 1; }

# The marker distinguishes the intended AERIX rootfs from an arbitrary ext4 volume.
printf 'AERIX_ALPINE_ARM64\n' > "$ROOT/etc/aerix-rootfs"

cat > "$ROOT/init" <<'INIT'
#!/bin/busybox sh
BB=/bin/busybox
PATH=/sbin:/bin:/usr/sbin:/usr/bin
export PATH

fail() {
  echo "AERIX initramfs: ERROR: $*" >/dev/console 2>/dev/null || echo "AERIX initramfs: ERROR: $*" 
  echo "AERIX initramfs: emergency shell; type reboot only after diagnosis"
  exec "$BB" sh
}

mkdir -p /dev /proc /sys /newroot
"$BB" mount -t devtmpfs devtmpfs /dev 2>/dev/null || fail "cannot mount devtmpfs"
"$BB" mount -t proc proc /proc 2>/dev/null || fail "cannot mount proc"
"$BB" mount -t sysfs sysfs /sys 2>/dev/null || fail "cannot mount sysfs"

CMDLINE="$(cat /proc/cmdline)"
ROOT_PARTUUID=""
WAIT_SECONDS=30
for arg in $CMDLINE; do
  case "$arg" in
    aerix.root=*) ROOT_PARTUUID="${arg#aerix.root=}" ;;
    aerix.wait=*) WAIT_SECONDS="${arg#aerix.wait=}" ;;
  esac
done
[ -n "$ROOT_PARTUUID" ] || fail "missing aerix.root=<PARTUUID> kernel argument"
case "$WAIT_SECONDS" in ''|*[!0-9]*) fail "aerix.wait must be an integer" ;; esac
[ "$WAIT_SECONDS" -ge 1 ] && [ "$WAIT_SECONDS" -le 120 ] || fail "aerix.wait must be 1..120 seconds"

ROOT_DEV=""
COUNT=0
while [ "$COUNT" -lt "$WAIT_SECONDS" ]; do
  for UEVENT in /sys/class/block/*/uevent; do
    [ -r "$UEVENT" ] || continue
    NAME="${UEVENT%/uevent}"
    NAME="${NAME##*/}"
    grep -q '^DEVTYPE=partition$' "$UEVENT" || continue
    FOUND="$(sed -n 's/^PARTUUID=//p' "$UEVENT" | head -n 1)"
    if [ "$FOUND" = "$ROOT_PARTUUID" ] && [ -b "/dev/$NAME" ]; then
      ROOT_DEV="/dev/$NAME"
      break
    fi
  done
  [ -n "$ROOT_DEV" ] && break
  "$BB" sleep 1
  COUNT=$((COUNT + 1))
done
[ -n "$ROOT_DEV" ] || fail "PARTUUID $ROOT_PARTUUID not found after ${WAIT_SECONDS}s"

"$BB" mount -t ext4 -o ro "$ROOT_DEV" /newroot || fail "cannot mount $ROOT_DEV as read-only ext4"
[ -f /newroot/etc/aerix-rootfs ] || fail "AERIX rootfs marker missing"
[ -x /newroot/sbin/init ] || fail "Alpine /sbin/init missing or not executable"

mkdir -p /newroot/dev /newroot/proc /newroot/sys /newroot/run
"$BB" mount --move /dev /newroot/dev || fail "cannot move /dev"
"$BB" mount --move /proc /newroot/proc || fail "cannot move /proc"
"$BB" mount --move /sys /newroot/sys || fail "cannot move /sys"
exec "$BB" switch_root /newroot /sbin/init
fail "switch_root returned"
INIT
chmod 0755 "$ROOT/init"

# Keep the archive reproducible enough for CI and preserve executable modes.
ARCHIVE="$OUT_DIR/aerix-alpine-initramfs.cpio.gz"
(
  cd "$ROOT"
  find . -print0 | LC_ALL=C sort -z | cpio --null -o --format=newc --owner=0:0
) | gzip -n -9 > "$ARCHIVE"

gzip -t "$ARCHIVE"
gzip -dc "$ARCHIVE" | cpio -it >/dev/null
(cd "$OUT_DIR" && sha256sum "$(basename "$ARCHIVE")" > "$(basename "$ARCHIVE").sha256")
cat > "$OUT_DIR/alpine-initramfs-manifest.txt" <<EOF
AERIX Alpine ARM64 initramfs prototype
Input rootfs: $(basename "$ROOTFS_ARCHIVE")
Root selection: runtime kernel argument aerix.root=<confirmed-PARTUUID>
Filesystem: ext4, initially mounted read-only
Discovery: sysfs partition uevent PARTUUID; bounded wait (default 30s, max 120s)
Handoff: BusyBox switch_root to /sbin/init
Safety: no guessed PARTUUID; no automatic reboot loop; emergency shell on failure
Status: offline prototype only; not device-boot-tested; not flashable
EOF
echo "Built $ARCHIVE"
