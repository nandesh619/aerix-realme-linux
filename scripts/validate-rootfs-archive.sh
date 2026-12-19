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

tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
members="$tmp/members.txt"
tar -tzf "$archive" > "$members"
if grep -Eq '(^/|(^|/)\.\.(/|$))' "$members"; then
  echo "Unsafe path found in rootfs archive" >&2
  exit 1
fi
mkdir "$tmp/rootfs"
# Device nodes are intentionally not needed for archive-content checks. GitHub-hosted
# runners may prohibit mknod, so omit /dev entries during extraction and recreate
# only the directory. The archive itself remains unchanged and retains device nodes.
tar -xzf "$archive" -C "$tmp/rootfs" --exclude="./dev/*" --exclude="dev/*"
mkdir -p "$tmp/rootfs/dev"
root="$tmp/rootfs"

if [[ "$kind" == debian ]]; then
  test -s "$root/etc/os-release"
  test -x "$root/usr/bin/apt-get"
  test -e "$root/sbin/init" || test -e "$root/lib/systemd/systemd"
  grep -q '^ID=debian' "$root/etc/os-release"
else
  test -s "$root/etc/alpine-release"
  test -x "$root/sbin/apk"
  test -e "$root/sbin/init" || test -e "$root/bin/busybox"
fi

test -d "$root/srv/media"
test -d "$root/srv/appdata"
echo "PASS: $kind rootfs archive structure and required userspace files"
