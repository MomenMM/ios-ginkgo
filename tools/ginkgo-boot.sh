#!/bin/bash
# Build the ginkgo boot image: native-ADT + kernel payload + shim, header v0 gz.
#   tools/ginkgo-boot.sh [extra boot-args]
# Output: shim/out/ginkgo-v0gz.img (or shim/out/$OUTNAME.img); boot RAM-only with fastboot boot.
# env:
#   KERNEL       kernel Mach-O (default xnu/out/kernel.development.sweet)
#   GINKGO_FW    firmware dir (default ../ginkgo-data/gdump-pulled/fw)
#   GINKGO_TSFW  touch firmware (default $GINKGO_FW/novatek_ts_tianma_fw.bin)
#   GINKGO_GPUFW GPU firmware dir (default $GINKGO_FW; needs a610_zap.mdt, a610_zap.b02, a630_sqe.fw)
#   GPU=0|1 (default 1), INJECT=... (default backboardd,containermanagerd,containermanagerd_system)
#   TOUCH=2 CPUS=4 RW=0 OUTNAME=...
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT=$PWD
OUT=shim/out
mkdir -p "$OUT"
FW=${GINKGO_FW:-$ROOT/../ginkgo-data/gdump-pulled/fw}
GINKGO_TSFW=${GINKGO_TSFW:-$FW/novatek_ts_tianma_fw.bin}
GINKGO_GPUFW=${GINKGO_GPUFW:-$FW}
KERNEL=${KERNEL:-xnu/out/kernel.development.sweet}
export GINKGO_TSFW GINKGO_GPUFW
for f in "$KERNEL" "$GINKGO_TSFW" "$GINKGO_GPUFW/a610_zap.mdt" "$GINKGO_GPUFW/a610_zap.b02" "$GINKGO_GPUFW/a630_sqe.fw"; do
	[ -e "$f" ] || { echo "missing input: $f" >&2; exit 1; }
done
# Native RAM (dram-base 0xb0000000, size 0x4d000000): keeps the kernel out of the
# GPU pool (0x80000000..0xa0000000). Do NOT use --midmem.
python3 -I tools/mkadt.py "$OUT/ginkgo.adt" --native
ARGS="debug=0xc serial=3 cpus=${CPUS:-4} keepsyms=1 -noprogress rd=ufsroot0 unentitled_ios_sim_launch=1 ignition_level=1 wdt_test=no_user_checkin ufsrw=${RW:-0} rootrw=${RW:-0} launchd_unsecure_cache=1 wdt=-1 sweetfb_noconsole=1 sweetfb_hz=30 sweettouch=${TOUCH:-2} sweetbllevel=2047 sweetfb_native=1"
if [ "${GPU:-1}" != 0 ]; then
	ARGS="$ARGS gpu=1"
	inject=${INJECT-backboardd,containermanagerd,containermanagerd_system}
	[ -n "$inject" ] && ARGS="$ARGS topaz_inject=/topaz/lib/libtopaz-inject.dylib,$inject"
else
	ARGS="$ARGS gpu=0"
fi
ARGS="$ARGS ${*:-}"
python3 -I tools/mkpayload.py "$KERNEL" "$OUT/ginkgo.adt" "$OUT/payload-ginkgo.bin" --cmdline "$ARGS"
echo "cmdline: $ARGS"
TSFW="$GINKGO_TSFW" shim/build-ginkgo.sh "$ROOT/$OUT/payload-ginkgo.bin"
if [ -n "${OUTNAME:-}" ]; then
	cp "$OUT/ginkgo-v0gz.img" "$OUT/$OUTNAME.img"
	ls -la "$OUT/$OUTNAME.img"
fi
