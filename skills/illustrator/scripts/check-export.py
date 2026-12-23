#!/usr/bin/env python3
"""Check exported pictures: that each file exists, is whole, and its size in pixels or points. Reads only.

usage: check-export.py [--width W] [--height H] FILE...

Reads PNG, JPG, SVG and PDF. Exit 0 when every file is fine (and has the wanted size), 1 when one is not, 2 on wrong use.
"""
import argparse
import os
import re
import struct
import sys


def png(data):
    if not data.rstrip(b"\0").endswith(b"IEND\xaeB`\x82"):
        raise ValueError("the file is cut off")
    return struct.unpack(">II", data[16:24])


def jpg(data):
    i = 2
    while i + 9 < len(data):
        if data[i] != 0xFF:
            raise ValueError("damaged JPG")
        marker, size = data[i + 1], struct.unpack(">H", data[i + 2:i + 4])[0]
        if 0xC0 <= marker <= 0xCF and marker not in (0xC4, 0xC8, 0xCC):
            height, width = struct.unpack(">HH", data[i + 5:i + 9])
            return width, height
        i += 2 + size
    raise ValueError("no size found")


def svg(data):
    text = data.decode("utf-8", "replace")
    if "</svg>" not in text:
        raise ValueError("the file is cut off")
    box = re.search(r'viewBox="[-\d.]+[ ,]+[-\d.]+[ ,]+([\d.]+)[ ,]+([\d.]+)"', text)
    if not box:
        raise ValueError("no viewBox")
    return float(box[1]), float(box[2])


def pdf(data):
    if b"%%EOF" not in data[-2048:]:
        raise ValueError("the file is cut off")
    box = re.search(rb"/MediaBox\s*\[\s*([-\d.]+)\s+([-\d.]+)\s+([-\d.]+)\s+([-\d.]+)", data)
    if not box:
        return None
    left, bottom, right, top = (float(v) for v in box.groups())
    return right - left, top - bottom


def measure(path):
    with open(path, "rb") as file:
        data = file.read()
    if data.startswith(b"\x89PNG"):
        return "PNG", png(data)
    if data.startswith(b"\xff\xd8"):
        return "JPG", jpg(data)
    if data.startswith(b"%PDF"):
        return "PDF", pdf(data)
    if b"<svg" in data[:4096]:
        return "SVG", svg(data)
    raise ValueError("not a PNG, JPG, SVG or PDF")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--width", type=float)
    parser.add_argument("--height", type=float)
    parser.add_argument("files", nargs="+", metavar="FILE")
    args = parser.parse_args()
    failed = False
    for path in args.files:
        try:
            kind, size = measure(os.path.expanduser(path))
        except (OSError, ValueError, struct.error, IndexError) as error:
            print(f"FAIL {path}: {error}")
            failed = True
            continue
        shown = "size not readable" if size is None else f"{size[0]:g} x {size[1]:g}"
        wrong = (args.width or args.height) and (size is None or any(
            want is not None and abs(want - have) > 1 for want, have in zip((args.width, args.height), size)))
        failed = failed or bool(wrong)
        print(f"{'FAIL' if wrong else 'OK'} {path}: {kind}, {shown}, {os.path.getsize(os.path.expanduser(path)) // 1024} KB")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
