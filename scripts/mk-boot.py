#!/usr/bin/env python3
"""Set the kernel cmdline inside an Android boot image (header v3/v4).

usage: mk-boot.py <in.img> <out.img> "<cmdline>"
"""
import struct
import sys


def main():
    if len(sys.argv) != 4:
        print(__doc__)
        return 1
    inp, out, cmd = sys.argv[1], sys.argv[2], sys.argv[3]
    d = bytearray(open(inp, "rb").read())
    if d[:8] != b"ANDROID!":
        sys.exit(f"{inp}: not an Android boot image")
    hv = struct.unpack_from("<I", d, 40)[0]
    if hv == 4:
        off, maxlen = 44, 1536
    elif hv == 3:
        off, maxlen = 44, 1536
    elif hv == 2:
        off, maxlen = 40, 1536
    else:
        off, maxlen = 16, 512
    b = cmd.encode()
    if len(b) >= maxlen:
        sys.exit("cmdline too long")
    d[off:off + maxlen] = b"\x00" * maxlen
    d[off:off + len(b)] = b
    open(out, "wb").write(d)
    print(f"{out}: header_version={hv}, cmdline={cmd!r}")


if __name__ == "__main__":
    main()
