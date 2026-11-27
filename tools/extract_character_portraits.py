#!/usr/bin/env python3
"""Extract transparent creation-screen portraits from supplied reference PNGs."""

from __future__ import annotations

import collections
import struct
import zlib
from pathlib import Path

from extract_ui_assets import png_bytes


ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "assets" / "creation"
REFERENCES = {
    "guardian": Path(r"C:\Users\padi\AppData\Local\Temp\b2804e01-cf65-4d8e-a27b-9d2e3c01e44c.png"),
    "assassin": Path(r"C:\Users\padi\AppData\Local\Temp\b34fb3d0-cff2-4428-a5cb-b35b4fbf321f.png"),
    "gunner": Path(r"C:\Users\padi\AppData\Local\Temp\f23cb03c-f1f9-4213-8091-5014bde276b1.png"),
    "biochemist": Path(r"C:\Users\padi\AppData\Local\Temp\6d2310c1-20df-4512-98bb-9a8b3d67c05d.png"),
}


def read_png(path: Path) -> tuple[int, int, bytes]:
    data = path.read_bytes()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError(f"Invalid PNG: {path}")
    offset = 8
    width = height = color_type = bit_depth = 0
    compressed = bytearray()
    while offset < len(data):
        length = struct.unpack_from(">I", data, offset)[0]
        kind = data[offset + 4 : offset + 8]
        payload = data[offset + 8 : offset + 8 + length]
        offset += 12 + length
        if kind == b"IHDR":
            width, height, bit_depth, color_type, compression, filtering, interlace = struct.unpack(
                ">IIBBBBB", payload
            )
            if bit_depth != 8 or compression != 0 or filtering != 0 or interlace != 0:
                raise ValueError(f"Unsupported PNG encoding: {path}")
        elif kind == b"IDAT":
            compressed.extend(payload)
        elif kind == b"IEND":
            break

    channels = {2: 3, 6: 4}.get(color_type)
    if channels is None:
        raise ValueError(f"Unsupported PNG color type {color_type}: {path}")
    raw = zlib.decompress(compressed)
    stride = width * channels
    rows = bytearray()
    previous = bytearray(stride)
    position = 0
    for _ in range(height):
        filter_type = raw[position]
        position += 1
        source = raw[position : position + stride]
        position += stride
        row = bytearray(stride)
        for index, value in enumerate(source):
            left = row[index - channels] if index >= channels else 0
            up = previous[index]
            upper_left = previous[index - channels] if index >= channels else 0
            if filter_type == 0:
                predictor = 0
            elif filter_type == 1:
                predictor = left
            elif filter_type == 2:
                predictor = up
            elif filter_type == 3:
                predictor = (left + up) // 2
            elif filter_type == 4:
                estimate = left + up - upper_left
                distance_left = abs(estimate - left)
                distance_up = abs(estimate - up)
                distance_upper_left = abs(estimate - upper_left)
                predictor = left if distance_left <= distance_up and distance_left <= distance_upper_left else (up if distance_up <= distance_upper_left else upper_left)
            else:
                raise ValueError(f"Unsupported PNG filter {filter_type}")
            row[index] = (value + predictor) & 0xFF
        rows.extend(row)
        previous = row

    if channels == 4:
        return width, height, bytes(rows)
    pixels = bytearray(width * height * 4)
    for index in range(width * height):
        pixels[index * 4 : index * 4 + 3] = rows[index * 3 : index * 3 + 3]
        pixels[index * 4 + 3] = 255
    return width, height, bytes(pixels)


def color_distance(a: bytes, b: bytes) -> int:
    return abs(a[0] - b[0]) + abs(a[1] - b[1]) + abs(a[2] - b[2])


def extract(source: Path, destination: Path) -> None:
    width, height, pixels = read_png(source)
    crop_left, crop_top, crop_right, crop_bottom = 410, 145, 1135, 1150
    crop_width = crop_right - crop_left
    crop_height = crop_bottom - crop_top
    colors = []
    for y in range(crop_top, crop_bottom):
        row = []
        for x in range(crop_left, crop_right):
            offset = (y * width + x) * 4
            row.append(pixels[offset : offset + 3])
        colors.append(row)

    background = bytearray(crop_width * crop_height)
    queue: collections.deque[tuple[int, int]] = collections.deque()

    def seed(x: int, y: int) -> None:
        index = y * crop_width + x
        if not background[index]:
            background[index] = 1
            queue.append((x, y))

    for x in range(crop_width):
        seed(x, 0)
        seed(x, crop_height - 1)
    for y in range(crop_height):
        seed(0, y)
        seed(crop_width - 1, y)

    while queue:
        x, y = queue.popleft()
        current = colors[y][x]
        for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
            if nx < 0 or ny < 0 or nx >= crop_width or ny >= crop_height:
                continue
            index = ny * crop_width + nx
            if background[index]:
                continue
            if color_distance(colors[y][x], colors[ny][nx]) <= 3:
                background[index] = 1
                queue.append((nx, ny))

    # Keep only the largest remaining component, which is the character.
    visited = bytearray(crop_width * crop_height)
    components: list[list[int]] = []
    for start_y in range(crop_height):
        for start_x in range(crop_width):
            start_index = start_y * crop_width + start_x
            if background[start_index] or visited[start_index]:
                continue
            component: list[int] = []
            queue.clear()
            queue.append((start_x, start_y))
            visited[start_index] = 1
            while queue:
                x, y = queue.popleft()
                component.append(y * crop_width + x)
                current = colors[y][x]
                for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    if nx < 0 or ny < 0 or nx >= crop_width or ny >= crop_height:
                        continue
                    index = ny * crop_width + nx
                    if visited[index] or background[index]:
                        continue
                    if color_distance(current, colors[ny][nx]) <= 4:
                        visited[index] = 1
                        queue.append((nx, ny))
            if len(component) > 180:
                components.append(component)
    components.sort(key=len, reverse=True)
    keep: set[int] = set()
    for component in components:
        xs = [index % crop_width for index in component]
        if min(xs) < 55 or max(xs) > crop_width - 55:
            continue
        keep.update(component)

    output = bytearray(crop_width * crop_height * 4)
    for index in range(crop_width * crop_height):
        if index not in keep:
            continue
        y, x = divmod(index, crop_width)
        source_offset = ((y + crop_top) * width + x + crop_left) * 4
        target_offset = index * 4
        output[target_offset : target_offset + 4] = pixels[source_offset : source_offset + 4]

    # A tiny 1px edge feather softens the extraction boundary.
    alpha_source = bytearray(1 if index in keep else 0 for index in range(crop_width * crop_height))
    for y in range(1, crop_height - 1):
        for x in range(1, crop_width - 1):
            index = y * crop_width + x
            if keep and index in keep:
                continue
            neighbors = alpha_source[index - 1] + alpha_source[index + 1] + alpha_source[index - crop_width] + alpha_source[index + crop_width]
            if neighbors >= 2:
                output[index * 4 + 3] = 120

    OUTPUT.mkdir(parents=True, exist_ok=True)
    destination.write_bytes(png_bytes(crop_width, crop_height, bytes(output)))
    print(f"Extracted {destination.name}: {crop_width}x{crop_height}, foreground={len(keep)}")


def extract_stage(source: Path, destination: Path) -> None:
    """Keep the original gradient around the model and feather only the crop edge."""
    width, height, pixels = read_png(source)
    crop_left, crop_top, crop_right, crop_bottom = 425, 130, 1135, 1095
    crop_width = crop_right - crop_left
    crop_height = crop_bottom - crop_top
    output = bytearray(crop_width * crop_height * 4)
    feather = 80.0
    for y in range(crop_height):
        for x in range(crop_width):
            source_offset = ((y + crop_top) * width + x + crop_left) * 4
            target_offset = (y * crop_width + x) * 4
            output[target_offset : target_offset + 4] = pixels[source_offset : source_offset + 4]
            edge_distance = min(x, y, crop_width - 1 - x, crop_height - 1 - y)
            output[target_offset + 3] = min(255, int(255 * edge_distance / feather))
    OUTPUT.mkdir(parents=True, exist_ok=True)
    destination.write_bytes(png_bytes(crop_width, crop_height, bytes(output)))
    print(f"Extracted stage {destination.name}: {crop_width}x{crop_height}")


def main() -> None:
    for name, source in REFERENCES.items():
        extract_stage(source, OUTPUT / f"{name}_portrait.png")


if __name__ == "__main__":
    main()
