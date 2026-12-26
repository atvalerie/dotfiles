#!/usr/bin/env python3
"""Colour lookups for the capture overlay and editor.

Reads a screenshot (a binary PPM from grim -t ppm, or anything ffmpeg decodes),
prints "ready W H", then answers each "x y" line on stdin (image pixels) with
"x y #rrggbb".
"""
import struct
import subprocess
import sys

path = sys.argv[1]
with open(path, "rb") as f:
    data = f.read()

if data[:2] == b"P6":
    # header: P6 <ws> W <ws> H <ws> MAXVAL <one ws> pixels
    fields, i = [], 0
    while len(fields) < 4:
        while data[i:i + 1].isspace():
            i += 1
        if data[i:i + 1] == b"#":              # comment line
            i = data.index(b"\n", i) + 1
            continue
        j = i
        while not data[j:j + 1].isspace():
            j += 1
        fields.append(data[i:j])
        i = j
    if fields[3] != b"255":
        sys.exit("not an 8-bit PPM")
    w, h = int(fields[1]), int(fields[2])
    raw = memoryview(data)[i + 1:]
else:
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        sys.exit("not a PPM or PNG")
    w, h = struct.unpack(">II", data[16:24])
    raw = subprocess.run(
        ["ffmpeg", "-loglevel", "quiet", "-i", path, "-f", "rawvideo", "-pix_fmt", "rgb24", "-"],
        capture_output=True, check=True).stdout
del data
print(f"ready {w} {h}", flush=True)

for line in sys.stdin:
    try:
        x, y = (int(float(v)) for v in line.split()[:2])
    except ValueError:
        continue
    if 0 <= x < w and 0 <= y < h:
        k = (y * w + x) * 3
        print(f"{x} {y} #{raw[k]:02x}{raw[k + 1]:02x}{raw[k + 2]:02x}", flush=True)
