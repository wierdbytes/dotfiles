#!/bin/bash
# Hardware video encoding on an M1 with the macOS 13.5 firmware: build the
# kernel's apple-ave driver with 22g74.patch through DKMS, which builds it again
# after every kernel update. See "The encoder driver" in
# home/dot_config/obs-studio/README.md.
#
# Does nothing on other machines, or if the kernel's own driver is enough.
# To take the driver from a newer kernel, change the tag and run it again.
set -euo pipefail

tag=aurora-7.3.0-22
name=apple-ave-t8103
version=${tag#aurora-}
version=${version//-/.}

say() { echo "[apple-ave]: $*"; }

as_root() {
  local stage=$1 old
  pacman -S --needed --noconfirm dkms linux-aurora-headers clang llvm lld
  for old in /usr/src/"$name"-*/; do
    [ -d "$old" ] || continue
    old=${old%/}
    dkms remove "$name/${old##*-}" --all || true
    rm -rf "$old"
  done
  cp -r --no-preserve=ownership "$stage" "/usr/src/$name-$version"
  dkms install "$name/$version" -k "$(uname -r)"

  # The loaded driver has failed to start, so it is free to go. A working one
  # may be in use: leave that for the next boot.
  if [ ! -e /sys/bus/platform/drivers/apple-ave/*.video-codec ]; then
    rmmod apple_ave 2>/dev/null || true
    modprobe apple_ave
  fi
}

if [ "${1:-}" = --as-root ]; then
  as_root "$2"
  exit
fi

grep -qzx 'apple,t8103' /proc/device-tree/compatible 2>/dev/null || exit 0
[ "$(tr -d '\0' </proc/device-tree/chosen/asahi,os-fw-version)" = 13.5 ] || exit 0

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
stage=$work/stage
mkdir -p "$stage/patches"
cp "$here/22g74.patch" "$stage/patches/"
sed "s/@VERSION@/$version/" "$here/dkms.conf" >"$stage/dkms.conf"

# dkms.conf uses variables that only dkms sets.
kernels=$(set +u; . "$stage/dkms.conf"; echo "$BUILD_EXCLUSIVE_KERNEL")
if ! [[ $(uname -r) =~ $kernels ]]; then
  say "kernel $(uname -r) does not need the patched driver"
  exit 0
fi

say "getting the driver of $tag ..."
git -c advice.detachedHead=false clone -q --depth 1 --filter=blob:none --sparse \
  -b "$tag" https://github.com/omacom/linux-aurora "$work/linux"
git -C "$work/linux" sparse-checkout set drivers/media/platform/apple/ave
cp -r "$work"/linux/drivers/media/platform/apple/{ave,apple-video-nr.h} "$stage/"

say "building and installing it (root) ..."
sudo bash "$here/install.sh" --as-root "$stage"

say "done; the kernel log must say 'firmware build 22G74':"
journalctl -k -b --no-pager | grep 'apple-ave .*firmware' | tail -3
