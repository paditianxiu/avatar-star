#!/usr/bin/env python3
"""Convert the AvatarStar UI assets used by the class-selection screen.

The unpacked game stores UI art as TGA or DXT3/DXT5 DDS files. This script
keeps the conversion dependency-free so the source textures remain traceable
to the original cache.
"""

from __future__ import annotations

import binascii
import struct
import sys
import zlib
from pathlib import Path


def png_bytes(width: int, height: int, pixels: bytes) -> bytes:
    """Encode top-to-bottom RGBA bytes as a PNG."""

    def chunk(kind: bytes, payload: bytes) -> bytes:
        return (
            struct.pack(">I", len(payload))
            + kind
            + payload
            + struct.pack(">I", binascii.crc32(kind + payload) & 0xFFFFFFFF)
        )

    stride = width * 4
    scanlines = b"".join(
        b"\x00" + pixels[row * stride : (row + 1) * stride]
        for row in range(height)
    )
    return (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress(scanlines, 9))
        + chunk(b"IEND", b"")
    )


def read_tga(path: Path) -> tuple[int, int, bytes]:
    data = path.read_bytes()
    if len(data) < 18:
        raise ValueError(f"Invalid TGA: {path}")
    id_length, color_map_type, image_type = data[0], data[1], data[2]
    width, height = struct.unpack_from("<HH", data, 12)
    bpp, descriptor = data[16], data[17]
    if color_map_type != 0 or image_type not in (2, 10) or bpp not in (24, 32):
        raise ValueError(
            f"Unsupported TGA {path}: type={image_type}, bpp={bpp}, map={color_map_type}"
        )

    offset = 18 + id_length
    source_pixels = width * height
    pixels = bytearray(source_pixels * 4)
    output_index = 0

    def write_pixel(offset_in: int) -> None:
        nonlocal output_index
        b, g, r = data[offset_in : offset_in + 3]
        a = data[offset_in + 3] if bpp == 32 else 255
        pixels[output_index : output_index + 4] = bytes((r, g, b, a))
        output_index += 4

    step = bpp // 8
    if image_type == 2:
        for index in range(source_pixels):
            write_pixel(offset + index * step)
    else:
        while output_index < source_pixels * 4:
            packet = data[offset]
            offset += 1
            count = (packet & 0x7F) + 1
            if packet & 0x80:
                for _ in range(count):
                    write_pixel(offset)
                offset += step
            else:
                for _ in range(count):
                    write_pixel(offset)
                    offset += step

    # Most source textures use a bottom-left origin (descriptor bit 5 = 0).
    if not (descriptor & 0x20):
        row_size = width * 4
        flipped = bytearray(len(pixels))
        for row in range(height):
            flipped[row * row_size : (row + 1) * row_size] = pixels[
                (height - row - 1) * row_size : (height - row) * row_size
            ]
        pixels = flipped
    return width, height, bytes(pixels)


def rgb565(value: int) -> tuple[int, int, int]:
    r = ((value >> 11) & 0x1F) * 255 // 31
    g = ((value >> 5) & 0x3F) * 255 // 63
    b = (value & 0x1F) * 255 // 31
    return r, g, b


def read_dds(path: Path) -> tuple[int, int, bytes]:
    data = path.read_bytes()
    if data[:4] != b"DDS " or len(data) < 128:
        raise ValueError(f"Invalid DDS: {path}")
    height, width = struct.unpack_from("<II", data, 12)
    fourcc = data[84:88]
    block_bytes = {b"DXT1": 8, b"DXT3": 16, b"DXT5": 16}.get(fourcc)
    if block_bytes is None:
        raise ValueError(f"Unsupported DDS format {fourcc!r}: {path}")

    pixels = bytearray(width * height * 4)
    offset = 128
    for block_y in range((height + 3) // 4):
        for block_x in range((width + 3) // 4):
            block = data[offset : offset + block_bytes]
            offset += block_bytes
            if fourcc == b"DXT3":
                alpha_data = block[:8]
                color_data = block[8:]
                alphas = []
                for value in alpha_data:
                    alphas.extend(((value & 0x0F) * 17, (value >> 4) * 17))
            elif fourcc == b"DXT5":
                alpha0, alpha1 = block[0], block[1]
                alpha_indices = int.from_bytes(block[2:8], "little")
                if alpha0 > alpha1:
                    palette = [alpha0, alpha1]
                    palette += [
                        ((7 - i) * alpha0 + i * alpha1) // 7 for i in range(1, 7)
                    ]
                else:
                    palette = [alpha0, alpha1]
                    palette += [
                        ((5 - i) * alpha0 + i * alpha1) // 5 for i in range(1, 5)
                    ]
                    palette += [0, 255]
                alphas = [
                    palette[(alpha_indices >> (3 * i)) & 0x7] for i in range(16)
                ]
                color_data = block[8:]
            else:
                alphas = [255] * 16
                color_data = block

            color0, color1 = struct.unpack_from("<HH", color_data, 0)
            c0, c1 = rgb565(color0), rgb565(color1)
            if color0 > color1 or fourcc == b"DXT1":
                palette = [
                    c0,
                    c1,
                    tuple((2 * a + b) // 3 for a, b in zip(c0, c1)),
                    tuple((a + 2 * b) // 3 for a, b in zip(c0, c1)),
                ]
            else:
                palette = [
                    c0,
                    c1,
                    tuple((a + b) // 2 for a, b in zip(c0, c1)),
                    (0, 0, 0),
                ]
            indices = struct.unpack_from("<I", color_data, 4)[0]
            for pixel in range(16):
                px = block_x * 4 + (pixel & 3)
                py = block_y * 4 + (pixel >> 2)
                if px >= width or py >= height:
                    continue
                color = palette[(indices >> (2 * pixel)) & 0x3]
                target = (py * width + px) * 4
                pixels[target : target + 4] = bytes((*color, alphas[pixel]))
    return width, height, bytes(pixels)


def convert(source: Path, destination: Path) -> None:
    if source.suffix.lower() == ".dds":
        width, height, pixels = read_dds(source)
    else:
        width, height, pixels = read_tga(source)
    destination.parent.mkdir(parents=True, exist_ok=True)
    destination.write_bytes(png_bytes(width, height, pixels))
    print(f"{source.name} -> {destination} ({width}x{height})")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit("usage: extract_ui_assets.py MANIFEST DESTINATION_ROOT")
    manifest = Path(sys.argv[1])
    root = Path(sys.argv[2])
    for line in manifest.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        source_name, destination_name = line.split("|", 1)
        convert(Path(source_name), root / destination_name)
