#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 2 ]]; then
  echo "Usage: $0 <debian|alpine> <rootfs.tar.gz>" >&2
  exit 2
fi
kind="$1"
archive="$2"
[[ -f "$archive" && -s "$archive" ]] || { echo "Missing or empty archive: $archive" >&2; exit 1; }
case "$kind" in debian|alpine) ;; *) echo "Unknown rootfs type: $kind" >&2; exit 2 ;; esac

tar -tzf "$archive" > /tmp/aerix-rootfs-members.txt
if grep -Eq '(^/|(^|/)\.\.(/|$))' /tmp/aerix-rootfs-members.txt; then
  echo "Unsafe path found in rootfs archive" >&2
  exit 1
fi
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp" /tmp/aerix-rootfs-members.txt' EXIT
tar -xzf "$archive" -C "$tmp"

if [[ "$kind" == debian ]]; then
  test -s "$tmp/etc/os-release"
  test -x "$tmp/usr/bin/apt-get"
  test -e "$tmp/sbin/init" || test -e "$tmp/lib/systemd/systemd"
  grep -q '^ID=debian' "$tmp/etc/os-release"
else
  test -s "$tmp/etc/alpine-release"
  test -x "$tmp/sbin/apk"
  test -e "$tmp/sbin/init" || test -e "$tmp/bin/busybox"
fi

test -d "$tmp/srv/media"
test -d "$tmp/srv/appdata"
echo "PASS: $kind rootfs archive structure and required userspace files"
