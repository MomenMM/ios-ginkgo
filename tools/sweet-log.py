#!/usr/bin/env python3
"""Decode the SWEET persistent console log (kernel patch 0047).

  sweet-log.py AREA.bin [OUT.txt]

AREA.bin is the log area at the end of the userdata partition as read by
tools/sweet-log-pull.sh: one header block ("SWEETLOG", u32 version, u32 ring
size, u64 total bytes, u64 flush seq), then the ring. The header block is the
device's logical block size: 512 bytes on ginkgo eMMC (8193 sectors total),
4096 bytes on topaz UFS (1025 blocks total). If AREA.bin has no trailing
padding, the header size is len(data) - ring size; an explicit HEADER_BYTES
third argument overrides it. Byte n of the console stream is at ring offset
n % size.
"""
import struct, sys

data = open(sys.argv[1], 'rb').read()
magic, version, size, total, seq = struct.unpack_from('<8sIIQQ', data, 0)
if magic != b'SWEETLOG':
    sys.exit('no SWEETLOG header (log never flushed, or wrong area)')
if len(sys.argv) > 3:
    HDR = int(sys.argv[3])
elif 8 <= len(data) - size <= 65536:
    HDR = len(data) - size          # 512 on ginkgo, 4096 on topaz/UFS
else:
    HDR = 512
if HDR + size > len(data):
    sys.exit(f'truncated log area: header {HDR} + ring {size} > {len(data)} bytes')
ring = data[HDR:HDR + size]
if total <= size:
    text = ring[:total]
else:
    start = total % size
    text = ring[start:] + ring[:start]
out = text.decode('utf-8', 'replace').replace('\r', '')
print(f'# version {version}, ring {size}, total {total} bytes, flush #{seq}'
      f'{" (wrapped: oldest bytes lost)" if total > size else ""}', file=sys.stderr)
if len(sys.argv) > 2:
    open(sys.argv[2], 'w').write(out)
else:
    sys.stdout.write(out)
