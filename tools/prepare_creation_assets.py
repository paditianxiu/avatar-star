"""Prepare the original creation UI and male/female avatar catalog.

Run with the bundled Python runtime (Pillow is required), then run
export_character_models.py. The unpacked game is read-only input.
"""

from __future__ import annotations

import json
import re
from pathlib import Path

from PIL import Image, ImageChops, ImageOps

ROOT = Path(__file__).resolve().parents[1]
CACHE = Path(r"C:\Game\Remake-Game\game-source\AvatarStar_cache")
AVATAR = CACHE / "mesh/character/thirdperson/avatar"

PALETTES = {
    "guardian": {"hair": [(0.3, 1.8, 1.6), (0.55, 0.48, 0.35), (2.0, 1.6, 0.25)], "outfit": [(0.8, 0.62, 0.45), (0.25, 1.35, 1.55), (2.0, 1.65, 0.35)]},
    "assassin": {"hair": [(1.4, 0.65, 1.15), (0.5, 0.4, 0.48), (1.3, 0.65, 1.2)], "outfit": [(1.2, 0.6, 1.1), (0.9, 0.8, 0.75), (1.5, 0.7, 1.25)]},
    "gunner": {"hair": [(2.5, 1.9, 0.28), (0.6, 0.4, 0.25), (2.0, 0.7, 0.15)], "outfit": [(1.55, 1.35, 0.95), (2.0, 0.85, 0.25), (1.4, 1.15, 0.65)]},
    "biochemist": {"hair": [(0.6, 0.5, 0.45), (0.35, 0.3, 0.28), (1.7, 0.25, 0.15)], "outfit": [(0.7, 0.6, 0.5), (0.5, 0.45, 0.4), (1.5, 0.15, 0.1)]},
}


def hair_variants(outfit: str) -> list[tuple[str, str]]:
    paths = sorted((AVATAR / "head/hair").glob(f"mesh_{outfit}*_hair*.mesh"))
    base = next((p for p in paths if p.stem in (f"mesh_{outfit}_hair_lod0", f"mesh_{outfit}_hair")), None)
    if base:
        paths.remove(base)
        paths.insert(0, base)
    preferred = {"guardman": "guardman02", "heavyman": "heavymansss", "malecommandos": "malecommandosss"}.get(outfit)
    preferred_path = next((path for path in paths if preferred and path.stem == f"mesh_{preferred}_hair_lod0"), None)
    if preferred_path:
        paths.remove(preferred_path)
        paths.insert(0, preferred_path)
    result = []
    for path in paths:
        name = path.stem.removeprefix("mesh_").removesuffix("_lod0")
        texture = path.with_name(f"tex_{name}_c.dds")
        if texture.exists():
            result.append((path.relative_to(AVATAR).as_posix(), texture.relative_to(AVATAR).as_posix()))
    return result[:4]


def belt_variants(outfit: str) -> list[list[tuple[str, str]]]:
    from pdemodels.mesh_any.parser import MeshParser

    groups: dict[str, list[tuple[str, str]]] = {}
    for path in sorted((AVATAR / "trinket/lowerbody").glob(f"mesh_{outfit}*_trinket*.mesh")):
        obj = MeshParser().parse_file(str(path))[0]
        texture = CACHE / obj["colormap"]["colormap"]["path"].lstrip("/")
        if texture.exists():
            name = path.stem.removeprefix("mesh_").split("_trinket")[0]
            group = re.sub(r"\d+$", "", name)
            groups.setdefault(group, []).append((path.relative_to(AVATAR).as_posix(), texture.relative_to(AVATAR).as_posix()))
    parts = list(groups.values())[:3]
    if not parts:
        for path in sorted((AVATAR / "trinket/upperbody").glob(f"mesh_{outfit}*_trinket*.mesh")):
            obj = MeshParser().parse_file(str(path))[0]
            texture = CACHE / obj["colormap"]["colormap"]["path"].lstrip("/")
            if texture.exists():
                parts.append([(path.relative_to(AVATAR).as_posix(), texture.relative_to(AVATAR).as_posix())])
            if len(parts) == 3:
                break
    return parts + [[]]


def fixed_parts(outfit: str) -> list[tuple[str, str]]:
    from pdemodels.mesh_any.parser import MeshParser

    result = []
    # Shoulder and forearm armor are separate meshes belonging to the outfit.
    for path in sorted((AVATAR / "trinket/upperbody").glob(f"mesh_{outfit}*_trinket*.mesh")):
        name = path.stem.removeprefix("mesh_").split("_trinket")[0]
        if not name.startswith(outfit) or not re.fullmatch(r"\d{2}", name[len(outfit):]):
            continue
        obj = MeshParser().parse_file(str(path))[0]
        texture = CACHE / obj["colormap"]["colormap"]["path"].lstrip("/")
        if texture.exists():
            result.append((path.relative_to(AVATAR).as_posix(), texture.relative_to(AVATAR).as_posix()))
    return result


def character_profiles(characters: dict) -> dict:
    profiles = {}
    catalog = {}
    outfits = {
        "guardian": ["guardman", "guardwoman"],
        "assassin": ["malecommandos", "femalecommandos"],
        "gunner": ["heavyman", "heavywoman"],
        "biochemist": ["shenghuanan00", "shenghuanv03"],
    }
    for key, base in characters.items():
        catalog[key] = []
        for index, outfit in enumerate(outfits[key]):
            data = dict(base)
            data["outfit"] = outfit
            data["palette"] = PALETTES[key]
            data["skin_tint"] = [0.95, 0.67, 0.45, 1.0]
            # The female biochemist has no separate trouser texture.
            if not (AVATAR / f"dress/trousers/tex_{outfit}_trousers_c.dds").exists():
                data["trousers_outfit"] = "shenghuanan00"
            hair_outfit = outfit if key != "biochemist" or index == 1 else "shenghuazongshi"
            data["hairstyles"] = hair_variants(hair_outfit)
            data["belt_accessories"] = belt_variants(outfit)
            data["fixed_parts"] = fixed_parts(outfit)
            data["headwear"] = [
                (f"head/helmet/mesh_{name}_helmet_lod0.mesh", f"head/helmet/tex_{name}_helmet_c.dds")
                for name in ["shenghuanan00", "shenghuanan01", "shenghuanan02"]
            ] if key == "biochemist" else []
            data["accessories"] = []
            face = outfit if key != "biochemist" else "heiyansheshou"
            data["eyes"] = [face] + [name for name in base["eyes"] if name != face][:3]
            data["mouths"] = [face] + [name for name in base["mouths"] if name != face][:3]
            model_key = key if index == 0 else key + "_female"
            profiles[model_key] = data
            catalog[key].append({
                "model": model_key,
                "gender": "male" if index == 0 else "female",
                "outfit": outfit,
                "eyes": data["eyes"],
                "mouths": data["mouths"],
                "headwear_count": len(data["headwear"]) if key == "biochemist" else len(data["hairstyles"]),
                "eyes_count": 0 if key == "biochemist" else len(data["eyes"]),
                "mouth_count": 0 if key == "biochemist" else len(data["mouths"]),
                "accessory_count": len(data["belt_accessories"]),
            })
    (ROOT / "assets/models/catalog.json").write_text(json.dumps(catalog, ensure_ascii=False, indent=2), encoding="utf-8")
    return profiles


def prepare_ui() -> None:
    mapping = {
        "skin_chara_BG01_10.tga": "creation/panel.png",
        "skin_chara_BG01_title01.tga": "creation/section.png",
        "skin_common_pagebar_BG.tga": "creation/value.png",
    }
    for side in ("left", "right"):
        for state in ("normal", "hover", "down", "disabled"):
            mapping[f"skin_common_pagebar_{side}_{state}.tga"] = f"creation/arrow_{side}_{state}.png"
    for body, source in ((1, "02"), (2, "01")):
        for state in ("normal", "hover", "down"):
            mapping[f"skin_chara_icon{source}_{state}.tga"] = f"creation/gender_{body}_{state}.png"
    for source, destination in mapping.items():
        target = ROOT / "assets" / destination
        target.parent.mkdir(parents=True, exist_ok=True)
        Image.open(CACHE / "ui/skinf" / source).save(target)
    for name in ["smg", "shotgun", "bow", "pistol", "sniperrifle", "knives", "grenade", "rpg", "machinegun", "grenadelauncher", "sprayer", "crossbow"]:
        Image.open(CACHE / f"ui/skinf/lobby/{name}_01.tga").save(ROOT / f"assets/weapons/{name}.png")


def prepare_faces() -> None:
    from extract_face_assets import TEXTURES, EYE_RECT, MOUTH_RECT

    names = set(TEXTURES) | {"heavywoman", "malecommandos"}
    iris_colors = {"guardman": (25, 200, 186), "guardwoman": (30, 185, 186), "heavyman": (161, 77, 25), "heavywoman": (175, 89, 30), "femalecommandos": (180, 60, 195), "malecommandos": (160, 65, 190)}
    for name in names:
        for part, rectangle in (("eye", EYE_RECT), ("mouth", MOUTH_RECT)):
            source = AVATAR / f"head/{part}/tex_{name}_{part}_c.dds"
            texture = Image.open(source).convert("RGBA").crop(rectangle)
            if part == "eye":
                # Keep the original eyelashes/white of the eye; recolor its RGB mask.
                mask_path = source.with_name(source.name.replace("_c.dds", "_m.dds"))
                if mask_path.exists():
                    masks = Image.open(mask_path).convert("RGB").crop(rectangle)
                    shade = texture.convert("L")
                    colored = ImageOps.colorize(shade, black="black", white="white", mid=iris_colors.get(name, (64, 170, 165)), midpoint=75)
                    result = texture.convert("RGB")
                    for channel, color in [("R", (60, 48, 40)), ("G", (25, 22, 20))]:
                        colored_line = ImageChops.multiply(Image.new("RGB", texture.size, color), Image.merge("RGB", (shade, shade, shade)))
                        result = Image.composite(colored_line, result, masks.getchannel(channel))
                    result = Image.composite(colored, result, masks.getchannel("B"))
                    result.putalpha(texture.getchannel("A"))
                    texture = result
            target = ROOT / f"assets/face/{name}_{part}.png"
            target.parent.mkdir(parents=True, exist_ok=True)
            texture.save(target)


if __name__ == "__main__":
    prepare_ui()
    prepare_faces()
    print("Prepared creation UI and original face textures")
