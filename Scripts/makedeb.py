#!/usr/bin/env python3
"""Assemble a .deb with correct ar member names.

macOS `/usr/bin/ar` stores long member names via a GNU name table, emitting
`#1/20` instead of `debian-binary`. Debian requires literal names, so we build
the ar container by hand: the 8-byte global magic `!<arch>\n`, then a 60-byte
header per member, in the exact order debian-binary, control.tar.gz,
data.tar.gz. Odd-length members are padded to the next even offset per the ar
spec (otherwise the next header lands one byte off and parsers see garbage).

Usage: makedeb.py <output.deb> <control.tar.gz> <data.tar.gz>
"""
import os
import sys

AR_MAGIC = b"!<arch>\n"


def ar_hdr(name: str, size: int) -> bytes:
    """One ar member header, always 60 bytes."""
    return (
        name.ljust(16)            # 16 name, literal
        + "0".ljust(12)           # 12 modification time
        + "0".ljust(6)            # 6 owner id
        + "0".ljust(6)            # 6 group id
        + "100644".ljust(8)       # 8 file mode
        + str(size).ljust(10)     # 10 file size
        + "`\n"                   # 2 terminator
    ).encode("ascii")


def main() -> int:
    if len(sys.argv) != 4:
        print("usage: makedeb.py <out.deb> <control.tar.gz> <data.tar.gz>", file=sys.stderr)
        return 2

    out, control, data = sys.argv[1:4]
    members = [
        ("debian-binary", b"2.0\n"),
        (os.path.basename(control), open(control, "rb").read()),
        (os.path.basename(data), open(data, "rb").read()),
    ]
    for name, _ in members:
        if len(name) > 16:
            print(f"FATAL: ar member name too long: {name}", file=sys.stderr)
            return 1

    with open(out, "wb") as f:
        f.write(AR_MAGIC)
        for name, payload in members:
            f.write(ar_hdr(name, len(payload)))
            f.write(payload)
            if len(payload) % 2:          # ar spec: pad odd members to even
                f.write(b"\x0A")

    print("wrote", out, os.path.getsize(out), "bytes")
    for name, payload in members:
        print("  member:", name, len(payload), "bytes")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
