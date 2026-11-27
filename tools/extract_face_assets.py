#!/usr/bin/env python3
"""Extract the first usable eye/mouth atlas cell as a transparent PNG."""

from __future__ import annotations

import importlib.util
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
GAME_HEAD = Path(
    r"C:\Game\Remake-Game\game-source\AvatarStar_cache"
    r"\mesh\character\thirdperson\avatar\head"
)
OUTPUT = ROOT / "assets" / "face"

spec = importlib.util.spec_from_file_location("avatarstar_asset_tools", ROOT / "tools" / "extract_ui_assets.py")
asset_tools = importlib.util.module_from_spec(spec)
assert spec.loader is not None
spec.loader.exec_module(asset_tools)

TEXTURES = {
    "guardman": ("guardman", "guardman"),
    "guardwoman": ("guardwoman", "guardwoman"),
    "femalecommandos": ("femalecommandos", "femalecommandos"),
    "heavyman": ("heavyman", "heavyman"),
    "nvhaidao": ("nvhaidao", "nvhaidao"),
    "malecommandos": ("malecommandos", "malecommandos"),
    "heiren": ("heiren", "heiren"),
    "heiyansheshou": ("heiyansheshou", "heiyansheshou"),
    "nvjing": ("nvjing", "nvjing"),
    "jieke": ("jieke", "jieke"),
}

# The source textures are 512px expression atlases. These rects isolate one
# complete, neutral eye and one smiling mouth from the shared atlas layout.
EYE_RECT = (8, 24, 120, 113)
MOUTH_RECT = (60, 164, 200, 212)


def crop_rgba(width: int, height: int, pixels: bytes, rect: tuple[int, int, int, int]) -> tuple[int, int, bytes]:
    left, top, right, bottom = rect
    cropped = bytearray()
    for y in range(top, bottom):
        start = (y * width + left) * 4
        cropped.extend(pixels[start : start + (right - left) * 4])
    return right - left, bottom - top, bytes(cropped)


def extract(source: Path, destination: Path, rect: tuple[int, int, int, int]) -> None:
    width, height, pixels = asset_tools.read_dds(source)
    crop_width, crop_height, crop_pixels = crop_rgba(width, height, pixels, rect)
    destination.write_bytes(asset_tools.png_bytes(crop_width, crop_height, crop_pixels))


def main() -> None:
    OUTPUT.mkdir(parents=True, exist_ok=True)
    for key, (eye_name, mouth_name) in TEXTURES.items():
        eye_source = GAME_HEAD / "eye" / f"tex_{eye_name}_eye_c.dds"
        mouth_source = GAME_HEAD / "mouth" / f"tex_{mouth_name}_mouth_c.dds"
        if not eye_source.exists() or not mouth_source.exists():
            raise FileNotFoundError(f"Missing face texture for {key}")
        extract(eye_source, OUTPUT / f"{key}_eye.png", EYE_RECT)
        extract(mouth_source, OUTPUT / f"{key}_mouth.png", MOUTH_RECT)
        print(f"Extracted {key}")


if __name__ == "__main__":
    main()
