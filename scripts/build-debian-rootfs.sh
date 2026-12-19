#!/usr/bin/env bash
set -euo pipefail

DEBIAN_SUITE="${DEBIAN_SUITE:-trixie}"
DEBIAN_MIRROR="${DEBIAN_MIRROR:-https://deb.debian.org/debian}"
ARCH="arm64"
WORK="${RUNNER_TEMP:-/tmp}/aerix-debian-rootfs"
ROOTFS="$WORK/rootfs"
DIST="${GITHUB_WORKSPACE:-$PWD}/dist"

# Refuse dangerous or unexpected cleanup targets before rm -rf.
[[ -n "$WORK" && "$WORK" != "/" && "$WORK" == */aerix-debian-rootfs ]] || {
  echo "Unsafe Debian work directory: $WORK" >&2; exit 2;
}
[[ -n "$DIST" && "$DIST" != "/" && "$DIST" != "$PWD" && "$DIST" == */dist ]] || {
  echo "Unsafe Debian output directory: $DIST" >&2; exit 2;
}

case "$DEBIAN_SUITE" in
  trixie) ;;
  *) echo "Unsupported suite: $DEBIAN_SUITE (this builder intentionally targets stable trixie)." >&2; exit 2 ;;
esac

for cmd in debootstrap chroot tar sha256sum; do
  command -v "$cmd" >/dev/null || { echo "Missing required command: $cmd" >&2; exit 1; }
done

rm -rf -- "$WORK" "$DIST"
mkdir -p "$ROOTFS" "$DIST"

# First stage downloads and unpacks ARM64 packages without executing target binaries.
debootstrap --foreign --arch="$ARCH" --variant=minbase \
  --include=apt,ca-certificates,systemd-sysv,systemd,udev,dbus,sudo,curl,wget,iproute2,iputils-ping,openssh-server,kmod,busybox-static,e2fsprogs,dosfstools,parted,procps,util-linux \
  "$DEBIAN_SUITE" "$ROOTFS" "$DEBIAN_MIRROR"

# GitHub's Ubuntu runner registers qemu-aarch64 through qemu-user-static/binfmt.
if [[ ! -x /usr/bin/qemu-aarch64-static ]]; then
  echo "qemu-aarch64-static is required for the ARM64 debootstrap second stage." >&2
  exit 1
fi
install -D -m 0755 /usr/bin/qemu-aarch64-static "$ROOTFS/usr/bin/qemu-aarch64-static"
chroot "$ROOTFS" /debootstrap/debootstrap --second-stage

cat > "$ROOTFS/etc/apt/sources.list" <<EOF
deb $DEBIAN_MIRROR $DEBIAN_SUITE main contrib non-free non-free-firmware
deb $DEBIAN_MIRROR $DEBIAN_SUITE-updates main contrib non-free non-free-firmware
deb https://security.debian.org/debian-security $DEBIAN_SUITE-security main contrib non-free non-free-firmware
EOF

chroot "$ROOTFS" apt-get update
chroot "$ROOTFS" apt-get -y --no-install-recommends upgrade
chroot "$ROOTFS" apt-get -y --no-install-recommends install \
  apt-utils locales tzdata systemd-timesyncd network-manager

# Make a generic, portable rootfs archive. Device-specific boot files are deliberately absent.
printf 'aerix-pad\n' > "$ROOTFS/etc/hostname"
cat > "$ROOTFS/etc/motd" <<'EOF'
AERIX Realme Linux
Experimental Debian ARM64 userspace (trixie).
This archive is not a bootable Realme Pad image.
EOF
cat > "$ROOTFS/etc/fstab.aerix-example" <<'EOF'
# Example only. Replace UUIDs after identifying actual microSD partitions.
# UUID=<ROOTFS-UUID>  /      ext4  defaults,noatime  0 1
# UUID=<DATA-UUID>    /srv   ext4  defaults,noatime  0 2
EOF
mkdir -p "$ROOTFS/srv/media" "$ROOTFS/srv/appdata" "$ROOTFS/root"
cat > "$ROOTFS/root/README-FIRST-BOOT.txt" <<'EOF'
AERIX Debian ARM64 rootfs archive.
Not a bootable image and not validated on the Realme Pad.
A device-specific initramfs, verified DTB/DTBO, MMC initialization,
rootfs handoff, networking and recovery path are still required.
No default password is configured. Create an administrator account
and configure SSH access before exposing this system to a network.
Do not flash this archive.
EOF

# Remove runner/QEMU identity and transient package data before archiving.
rm -f "$ROOTFS/usr/bin/qemu-aarch64-static"
rm -f "$ROOTFS/etc/ssh/ssh_host_"*
: > "$ROOTFS/etc/machine-id"
rm -f "$ROOTFS/var/lib/dbus/machine-id"
rm -rf "$ROOTFS/var/lib/apt/lists/"* "$ROOTFS/var/cache/apt/archives/"*.deb
mkdir -p "$ROOTFS/var/lib/apt/lists/partial" "$ROOTFS/var/cache/apt/archives/partial"

tar --numeric-owner --xattrs --acls -czf "$DIST/debian-$DEBIAN_SUITE-arm64-rootfs.tar.gz" -C "$ROOTFS" .
cat > "$DIST/manifest.txt" <<EOF
AERIX Debian ARM64 rootfs
Suite: $DEBIAN_SUITE
Architecture: $ARCH
Mirror: $DEBIAN_MIRROR
Build type: debootstrap minbase, foreign second stage under qemu-user-static
Purpose: userspace experiment only; not a bootable device image
EOF
(
  cd "$DIST"
  sha256sum "debian-$DEBIAN_SUITE-arm64-rootfs.tar.gz" manifest.txt > SHA256SUMS
)
echo "Created $DIST/debian-$DEBIAN_SUITE-arm64-rootfs.tar.gz"
