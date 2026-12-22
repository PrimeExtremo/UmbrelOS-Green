#!/usr/bin/env python3
"""Writes a tiny arm64 "Image" that prints KERNEL-<slot> on QEMU virt's UART and powers off."""
import struct
import sys

slot, path = sys.argv[1:]
code = [0xD2A12001]  # movz x1, #0x0900, lsl #16   (PL011 at 0x09000000)
for ch in f"\nKERNEL-{slot}\n":
    code += [0x52800000 | ord(ch) << 5, 0xB9000020]  # movz w0, #ch ; str w0, [x1]
# movz w0,#0x8400,lsl#16 ; movk w0,#8 ; hvc #0  = PSCI SYSTEM_OFF, then loop
code += [0x52B08000, 0x72800100, 0xD4000002, 0x14000000]
# Header from Documentation/arch/arm64/booting.rst; first word branches to offset 64.
header = struct.pack("<IIQQQQQQ4sI", 0x14000010, 0, 0, 0x10000, 0x8, 0, 0, 0, b"ARM\x64", 0)
assert len(header) == 64
with open(path, "wb") as f:
    f.write((header + struct.pack(f"<{len(code)}I", *code)).ljust(4096, b"\0"))
