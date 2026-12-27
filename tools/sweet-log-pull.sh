#!/bin/sh
# Read the SWEET console log (kernel patch 0047) from a phone booted into
# recovery (fastboot boot recovery/recovery.img; adb root shell).
#   tools/sweet-log-pull.sh OUT.txt
# Only reads the log area at the end of the userdata partition:
#   1 header block + 4 MiB ring, where the block size is the partition's
#   logical block size (ginkgo eMMC: 512 bytes -> 8193 sectors; topaz UFS:
#   4096 bytes -> 1025 blocks).
set -eu
out=${1:?usage: sweet-log-pull.sh OUT.txt}
dev=$(adb shell 'for d in /dev/block/by-name/userdata /dev/block/bootdevice/by-name/userdata; do [ -e $d ] && readlink -f $d && break; done' | tr -d '\r')
[ -n "$dev" ] || { echo "userdata block device not found" >&2; exit 1; }
bytes=$(adb shell "blockdev --getsize64 $dev" | tr -d '\r')
block=$(adb shell "blockdev --getss $dev 2>/dev/null || echo 512" | tr -d '\r')
case "$block" in
	512|4096) ;;
	*) block=512 ;;
esac
ring=$((4 * 1024 * 1024))
blocks=$((1 + ring / block))
skip=$((bytes / block - blocks))
adb exec-out "dd if=$dev bs=$block skip=$skip count=$blocks 2>/dev/null" > "$out.bin"
echo "$dev: $bytes bytes, block $block, read $blocks blocks at $skip ($(stat -c %s "$out.bin") bytes)" >&2
python3 -I "$(dirname "$0")/sweet-log.py" "$out.bin" "$out"
