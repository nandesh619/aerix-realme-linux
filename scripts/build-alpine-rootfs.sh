#!/usr/bin/env bash
set -euo pipefail

ALPINE_BRANCH="${ALPINE_BRANCH:-v3.23}"
ARCH="aarch64"
BASE_URL="https://dl-cdn.alpinelinux.org/alpine/${ALPINE_BRANCH}/releases/${ARCH}"
WORK="${RUNNER_TEMP:-/tmp}/aerix-rootfs"
DIST="${GITHUB_WORKSPACE:-$PWD}/dist"

# Refuse dangerous or unexpected cleanup targets before rm -rf.
[[ -n "$WORK" && "$WORK" != "/" && "$WORK" == */aerix-rootfs ]] || {
  echo "Unsafe Alpine work directory: $WORK" >&2; exit 2;
}
[[ -n "$DIST" && "$DIST" != "/" && "$DIST" != "$PWD" && "$DIST" == */dist ]] || {
  echo "Unsafe Alpine output directory: $DIST" >&2; exit 2;
}
[[ "$ALPINE_BRANCH" =~ ^v[0-9]+\.[0-9]+$ ]] || {
  echo "Invalid Alpine branch: $ALPINE_BRANCH" >&2; exit 2;
}

for cmd in curl tar sha256sum grep sort tail; do
  command -v "$cmd" >/dev/null || { echo "Missing required command: $cmd" >&2; exit 1; }
done

rm -rf -- "$WORK" "$DIST"
mkdir -p "$WORK/rootfs" "$DIST"

INDEX="$(curl -fsSL "$BASE_URL/")"
TARBALL="$(printf '%s' "$INDEX" | grep -oE 'alpine-minirootfs-[0-9]+\.[0-9]+\.[0-9]+-aarch64\.tar\.gz' | sort -Vu | tail -n1)"
if [[ -z "$TARBALL" ]]; then
  echo "Could not find Alpine minirootfs at $BASE_URL" >&2
  exit 1
fi

curl -fL "$BASE_URL/$TARBALL" -o "$WORK/minirootfs.tar.gz"
INPUT_SHA256="$(sha256sum "$WORK/minirootfs.tar.gz" | awk '{print $1}')"
tar -xzf "$WORK/minirootfs.tar.gz" -C "$WORK/rootfs"

mkdir -p "$WORK/rootfs/etc/apk" "$WORK/rootfs/etc/ssh" \
         "$WORK/rootfs/etc/runlevels/sysinit" "$WORK/rootfs/etc/runlevels/boot" \
         "$WORK/rootfs/etc/runlevels/default" "$WORK/rootfs/root" \
         "$WORK/rootfs/var/log" "$WORK/rootfs/srv/media" "$WORK/rootfs/srv/appdata"

printf 'aerix-pad\n' > "$WORK/rootfs/etc/hostname"
cat > "$WORK/rootfs/etc/motd" <<'EOF'
AERIX Realme Linux
Experimental headless Alpine userspace.
Device boot support is not yet configured.
EOF
cat > "$WORK/rootfs/etc/fstab.aerix-example" <<'EOF'
# Example only. Replace UUIDs after identifying actual microSD partitions.
# UUID=<ROOTFS-UUID>  /      ext4  defaults,noatime  0 1
# UUID=<DATA-UUID>    /srv   ext4  defaults,noatime  0 2
EOF
cat > "$WORK/rootfs/root/README-FIRST-BOOT.txt" <<'EOF'
This is a minimal Alpine ARM64 minirootfs archive, not a bootable Realme Pad image.
A device-specific initramfs, correct DTB, MMC initialization, USB gadget setup,
network configuration and OpenRC services are still required.
Do not flash this archive.
EOF

tar -czf "$DIST/alpine-aarch64-rootfs.tar.gz" -C "$WORK/rootfs" .
cat > "$DIST/manifest.txt" <<EOF
AERIX Alpine ARM64 rootfs
Release branch: $ALPINE_BRANCH
Input archive: $TARBALL
Architecture: $ARCH
Source: $BASE_URL/$TARBALL
Input SHA256: $INPUT_SHA256
Build type: Alpine minirootfs plus AERIX directory and first-boot metadata
Purpose: userspace experiment only; not a bootable device image
EOF
(
  cd "$DIST"
  sha256sum "alpine-aarch64-rootfs.tar.gz" manifest.txt > SHA256SUMS
)
echo "Created $DIST/alpine-aarch64-rootfs.tar.gz"
