#!/usr/bin/env python3
"""Export AvatarStar's layered avatar meshes as textured glTF files."""

from __future__ import annotations

import importlib.util
import json
import math
import struct
import sys
import types
from pathlib import Path

from PIL import Image, ImageChops


ROOT = Path(__file__).resolve().parents[1]
GAME_CACHE = Path(r"C:\Game\Remake-Game\game-source\AvatarStar_cache")
MODEL_TOOLS = Path(r"C:\Game\Remake-Game\tools\PDEModelTools\src")
AVATAR = GAME_CACHE / "mesh" / "character" / "thirdperson" / "avatar"
OUTPUT = ROOT / "assets" / "models"

spec = importlib.util.spec_from_file_location("avatarstar_asset_tools", ROOT / "tools" / "extract_ui_assets.py")
asset_tools = importlib.util.module_from_spec(spec)
assert spec.loader is not None
spec.loader.exec_module(asset_tools)

package = types.ModuleType("pdemodels")
package.__path__ = [str(MODEL_TOOLS)]
sys.modules["pdemodels"] = package
from pdemodels.mesh_any.parser import MeshParser as SourceMeshParser  # noqa: E402
from source_animation import read_skeleton, add_rig, add_skin_attributes  # noqa: E402


class MeshParser(SourceMeshParser):
    def parse_file(self, path):
        objects = super().parse_file(path)
        for obj in objects:
            obj["bone_names"] = list(self.obj_names)
        return objects


def mesh(relative: str) -> Path:
    return AVATAR / relative


def tex(relative: str) -> Path:
    return AVATAR / relative


def helmet(name: str) -> tuple[str, str]:
    return (
        f"head/helmet/mesh_{name}_helmet_lod0.mesh",
        f"head/helmet/tex_{name}_helmet_c.dds",
    )


def trinket(name: str) -> tuple[str, str]:
    return (
        f"trinket/aboveneck/mesh_{name}_trinket_lod0.mesh",
        f"trinket/aboveneck/tex_{name}_trinket_c.dds",
    )


CHARACTERS = {
    "guardian": {
        "outfit": "guardman",
        "skin_tint": [0.75, 0.55, 0.43, 1.0],
        "garment_tints": {
            "trousers": [0.20, 0.24, 0.25, 1.0],
            "shoes": [0.42, 0.28, 0.18, 1.0],
            "outerwear": [0.47, 0.38, 0.31, 1.0],
            "glove": [0.76, 0.74, 0.70, 1.0],
        },
        "hair": (
            "head/hair/mesh_guardman_hair_lod0.mesh",
            "head/hair/tex_guardman_hair_c.dds",
            [0.16, 0.94, 0.83, 1.0],
        ),
        "headwear": [helmet("germanysoldiers"), None, helmet("airforce"), helmet("huatoujing")],
        "eyes": ["guardman", "guardwoman", "femalecommandos", "heavyman"],
        "mouths": ["guardman", "guardwoman", "femalecommandos", "heavyman"],
        "accessories": [None, trinket("headseta"), ("trinket/aboveneck/mesh_glasses01_trinket_lod0.mesh", "trinket/aboveneck/tex_glasses_trinket01_c.dds"), ("trinket/aboveneck/mesh_halo_trinket.mesh", "trinket/aboveneck/tex_halo_trinket_c.dds")],
        "weapons": ["crossbow", "pistol", "knives"],
    },
    "assassin": {
        "outfit": "femalecommandos",
        "skin_tint": [0.77, 0.57, 0.46, 1.0],
        "garment_tints": {
            "trousers": [0.76, 0.73, 0.69, 1.0],
            "shoes": [0.16, 0.16, 0.20, 1.0],
            "outerwear": [0.74, 0.45, 0.70, 1.0],
            "glove": [0.33, 0.25, 0.42, 1.0],
        },
        "hair": (
            "head/hair/mesh_femalecommandos_hair_lod0.mesh",
            "head/hair/tex_femalecommandos_hair_c.dds",
            [0.77, 0.31, 0.85, 1.0],
        ),
        "headwear": [helmet("tezhongbing"), None, helmet("airforce"), helmet("huatoujing")],
        "eyes": ["femalecommandos", "nvhaidao", "guardwoman", "guardman"],
        "mouths": ["femalecommandos", "nvhaidao", "guardwoman", "guardman"],
        "accessories": [None, trinket("headsetb"), ("trinket/aboveneck/mesh_glasses02_trinket_lod0.mesh", "trinket/aboveneck/tex_glasses_trinket02_c.dds"), trinket("headsetc")],
        "weapons": ["pistol", "sniperrifle", "knives"],
    },
    "gunner": {
        "outfit": "heavyman",
        "skin_tint": [0.78, 0.58, 0.43, 1.0],
        "garment_tints": {
            "trousers": [0.62, 0.53, 0.42, 1.0],
            "shoes": [0.78, 0.38, 0.17, 1.0],
            "outerwear": [0.82, 0.51, 0.25, 1.0],
            "glove": [0.11, 0.11, 0.12, 1.0],
        },
        "hair": (
            "head/hair/mesh_heavyman_hair_lod0.mesh",
            "head/hair/tex_heavyman_hair_c.dds",
            [1.0, 0.78, 0.16, 1.0],
        ),
        "headwear": [helmet("huatoujing"), None, helmet("germanysoldiers"), helmet("airforce")],
        "eyes": ["heavyman", "malecommandos", "heiren", "guardman"],
        "mouths": ["heavyman", "malecommandos", "heiren", "guardman"],
        "accessories": [None, trinket("headsetc"), ("trinket/aboveneck/mesh_glasses01_trinket_lod0.mesh", "trinket/aboveneck/tex_glasses_trinket01_c.dds"), ("trinket/aboveneck/mesh_halo_trinket.mesh", "trinket/aboveneck/tex_halo_trinket_c.dds")],
        "weapons": ["grenade", "rpg", "machinegun"],
    },
    "biochemist": {
        "outfit": "shenghuanan00",
        "skin_tint": [0.68, 0.49, 0.42, 1.0],
        "garment_tints": {
            "trousers": [0.17, 0.16, 0.15, 1.0],
            "shoes": [0.13, 0.12, 0.11, 1.0],
            "outerwear": [0.35, 0.30, 0.27, 1.0],
            "glove": [0.12, 0.12, 0.11, 1.0],
        },
        "hair": (
            "head/hair/mesh_shenghuazongshi_hair_lod0.mesh",
            "head/hair/tex_shenghuazongshi_hair_c.dds",
            [0.52, 0.28, 0.26, 1.0],
        ),
        "headwear": [helmet("shenghuanan00"), None, helmet("shenghuaguaijie"), helmet("tezhongbing")],
        "eyes": ["heiyansheshou", "nvjing", "jieke", "guardman"],
        "mouths": ["heiyansheshou", "nvjing", "jieke", "guardman"],
        "accessories": [None, trinket("headseta"), ("trinket/aboveneck/mesh_glasses02_trinket_lod0.mesh", "trinket/aboveneck/tex_glasses_trinket02_c.dds"), ("trinket/aboveneck/mesh_halo_trinket.mesh", "trinket/aboveneck/tex_halo_trinket_c.dds")],
        "weapons": ["shotgun", "machinegun", "knives"],
    },
}


def align(buffer: bytearray) -> None:
    while len(buffer) % 4:
        buffer.append(0)


def append_view(buffer: bytearray, payload: bytes, target: int | None = None) -> dict:
    align(buffer)
    view = {"buffer": 0, "byteOffset": len(buffer), "byteLength": len(payload)}
    if target is not None:
        view["target"] = target
    buffer.extend(payload)
    return view


def rotate_z(point: tuple[float, float, float], pivot_x: float, angle: float, pivot_y: float = 0.0) -> tuple[float, float, float]:
    x, y, z = point
    local_x = x - pivot_x
    cosine = math.cos(angle)
    sine = math.sin(angle)
    local_y = y - pivot_y
    return (pivot_x + local_x * cosine - local_y * sine, pivot_y + local_y * cosine + local_x * sine, z)


def pose_arms(obj: dict, bone_names: list[str]) -> tuple[list, list]:
    """Preserve the bind pose; the original animation now poses the arms."""
    return list(obj["vertex_data"]), list(obj.get("normals", []))


def export_character(character_name: str, data: dict) -> None:
    destination = OUTPUT / character_name
    texture_dir = destination / "textures"
    texture_dir.mkdir(parents=True, exist_ok=True)
    binary = bytearray()
    views: list[dict] = []
    accessors: list[dict] = []
    images: list[dict] = []
    textures: list[dict] = []
    materials: list[dict] = []
    meshes: list[dict] = []
    nodes: list[dict] = []
    texture_indices: dict[Path, int] = {}
    bones = read_skeleton(GAME_CACHE / "skeleton/basemodel.skel")
    skin_document = {"accessors": accessors, "bufferViews": views}

    def add_geometry(obj: dict, positions: list, normals: list) -> tuple[dict, int]:
        uvs = obj.get("uvs", [])
        faces = obj.get("faces_data", [])
        if not positions or not faces:
            raise ValueError("Empty mesh geometry")
        index_data = b"".join(struct.pack("<I", index) for face in faces for index in face)
        index_view = len(views)
        views.append(append_view(binary, index_data, 34963))
        index_accessor = len(accessors)
        accessors.append({
            "bufferView": index_view,
            "componentType": 5125,
            "count": len(faces) * 3,
            "type": "SCALAR",
        })
        position_data = b"".join(struct.pack("<3f", *point) for point in positions)
        position_view = len(views)
        views.append(append_view(binary, position_data, 34962))
        xs = [p[0] for p in positions]
        ys = [p[1] for p in positions]
        zs = [p[2] for p in positions]
        position_accessor = len(accessors)
        accessors.append({
            "bufferView": position_view,
            "componentType": 5126,
            "count": len(positions),
            "type": "VEC3",
            "min": [min(xs), min(ys), min(zs)],
            "max": [max(xs), max(ys), max(zs)],
        })
        attributes = {"POSITION": position_accessor}
        if normals and len(normals) == len(positions):
            normal_data = b"".join(struct.pack("<3f", *normal) for normal in normals)
            normal_view = len(views)
            views.append(append_view(binary, normal_data, 34962))
            normal_accessor = len(accessors)
            accessors.append({
                "bufferView": normal_view,
                "componentType": 5126,
                "count": len(normals),
                "type": "VEC3",
            })
            attributes["NORMAL"] = normal_accessor
        if uvs:
            # The source uses Direct3D UVs; glTF images have a top-left origin.
            uv_data = b"".join(struct.pack("<2f", uv[0], 1.0 - uv[1]) for uv in uvs)
            uv_view = len(views)
            views.append(append_view(binary, uv_data, 34962))
            uv_accessor = len(accessors)
            accessors.append({
                "bufferView": uv_view,
                "componentType": 5126,
                "count": len(uvs),
                "type": "VEC2",
            })
            attributes["TEXCOORD_0"] = uv_accessor
        attributes.update(add_skin_attributes(skin_document, binary, obj, obj["bone_names"], bones))
        return attributes, index_accessor

    def add_texture(texture_rel: str | None) -> int | None:
        if not texture_rel:
            return None
        texture_path = tex(texture_rel).resolve()
        if texture_path in texture_indices:
            return texture_indices[texture_path]
        if not texture_path.exists():
            raise FileNotFoundError(texture_path)
        image = Image.open(texture_path).convert("RGBA")
        mask_path = texture_path.with_name(texture_path.name.replace("_c.dds", "_m.dds"))
        palette = data["palette"]
        if mask_path.exists() and mask_path != texture_path:
            masks = Image.open(mask_path).convert("RGB").resize(image.size, Image.Resampling.NEAREST).split()
            # Source RGB masks select the three original customizable colors.
            colors = palette["hair"] if "/hair/" in texture_rel else palette["outfit"]
            if data["outfit"] in ("malecommandos", "femalecommandos") and "/trousers/" in texture_rel:
                colors = [(1.65, 1.6, 1.5), (0.8, 0.6, 0.9), colors[2]]
            elif data["outfit"] in ("guardman", "guardwoman") and "/glove/" in texture_rel:
                colors = [(1.4, 1.45, 1.35), (1.6, 1.7, 1.6), colors[2]]
            original_rgb = image.convert("RGB")
            result = original_rgb.copy()
            for mask, color in zip(masks, colors):
                tinted = Image.merge("RGB", tuple(channel.point(lambda value, strength=strength: min(255, int(value * strength))) for channel, strength in zip(original_rgb.split(), color)))
                result = Image.composite(tinted, result, mask)
            result.putalpha(image.getchannel("A"))
            image = result
        image_name = f"tex_{len(images):02d}_{texture_path.stem}.png"
        image.save(texture_dir / image_name)
        image_index = len(images)
        images.append({"uri": f"textures/{image_name}", "name": texture_path.stem})
        texture_index = len(textures)
        textures.append({"source": image_index, "sampler": 0})
        texture_indices[texture_path] = texture_index
        return texture_index

    def add_material(
        name: str,
        texture_rel: str | None,
        tint: list[float],
        alpha_mode: str,
        double_sided: bool = False,
        metallic: float = 0.0,
        roughness: float = 0.8,
    ) -> int:
        pbr: dict = {
            "baseColorFactor": tint,
            "metallicFactor": metallic,
            "roughnessFactor": roughness,
        }
        texture_index = add_texture(texture_rel)
        if texture_index is not None:
            pbr["baseColorTexture"] = {"index": texture_index}
            pbr["baseColorFactor"] = [1, 1, 1, 1]
        material = {
            "name": name,
            "pbrMetallicRoughness": pbr,
            "alphaMode": alpha_mode,
            "doubleSided": double_sided,
        }
        if alpha_mode == "MASK":
            material["alphaCutoff"] = 0.08
        materials.append(material)
        return len(materials) - 1

    def add_mesh_node(
        node_name: str,
        attributes: dict,
        index_accessor: int,
        material_index: int,
        scale_value: float = 1.0,
        visible: bool = True,
    ) -> None:
        mesh_index = len(meshes)
        meshes.append({
            "name": node_name,
            "primitives": [{
                "attributes": attributes,
                "indices": index_accessor,
                "material": material_index,
            }],
        })
        node = {"name": node_name, "mesh": mesh_index}
        if not math.isclose(scale_value, 1.0):
            node["scale"] = [scale_value, scale_value, scale_value]
        if not visible:
            node["scale"] = [0.0, 0.0, 0.0]
        nodes.append(node)

    # The avatar body uses one UV layout with several alpha-masked material
    # layers. Exporting the same geometry per layer reproduces the original
    # outfit composition instead of a single flat skin material.
    body_path = mesh("basemodel/body01.mesh")
    body_parser = MeshParser()
    body_obj = body_parser.parse_file(str(body_path))[0]
    body_positions, body_normals = pose_arms(body_obj, body_parser.obj_names)
    body_attributes, body_indices = add_geometry(body_obj, body_positions, body_normals)

    outfit = data["outfit"]
    garment_tints = data["garment_tints"]
    body_layers = [
        ("body_skin", None, data["skin_tint"], "OPAQUE", 1.0, False),
        ("body_trousers", f"dress/trousers/tex_{data.get('trousers_outfit', outfit)}_trousers_c.dds", garment_tints["trousers"], "MASK", 1.002, False),
        ("body_shoes", f"dress/shoes/tex_{outfit}_shoes_c.dds", garment_tints["shoes"], "MASK", 1.004, False),
        ("body_outerwear", f"dress/outerwear/tex_{outfit}_outerwear_c.dds", garment_tints["outerwear"], "MASK", 1.007, False),
        ("body_gloves", f"dress/glove/tex_{outfit}_glove_c.dds", garment_tints["glove"], "MASK", 1.01, False),
    ]
    # These textures share the same UVs. Bake the layers into one opaque body
    # surface, as the original avatar shader does, to avoid overlapping shells.
    skin = tuple(round(channel * 255) for channel in data["skin_tint"])
    composite = Image.new("RGBA", (1024, 1024), skin)
    for _name, texture_rel, *_rest in body_layers[1:]:
        index = add_texture(texture_rel)
        layer = Image.open(destination / images[textures[index]["source"]]["uri"]).convert("RGBA")
        composite = Image.alpha_composite(composite, layer.resize(composite.size))
    composite.save(texture_dir / "body_composite.png")
    images.append({"uri": "textures/body_composite.png", "name": "body_composite"})
    textures.append({"source": len(images) - 1, "sampler": 0})
    materials.append({"name": "body_composite", "pbrMetallicRoughness": {
        "baseColorFactor": [1, 1, 1, 1], "baseColorTexture": {"index": len(textures) - 1},
        "metallicFactor": 0.0, "roughnessFactor": 0.8,
    }})
    add_mesh_node("body_surface", body_attributes, body_indices, len(materials) - 1)

    head_path = mesh("basemodel/head01.mesh")
    head_obj = MeshParser().parse_file(str(head_path))[0]
    head_attributes, head_indices = add_geometry(head_obj, list(head_obj["vertex_data"]), list(head_obj.get("normals", [])))
    linear_skin = [channel ** 2.2 for channel in data["skin_tint"][:3]] + [1.0]
    head_material = add_material("head_skin", None, linear_skin, "OPAQUE")
    add_mesh_node("head_skin", head_attributes, head_indices, head_material)

    eye_paths = {
        "eye_l": "basemodel/l_eye.mesh",
        "eye_r": "basemodel/r_eye.mesh",
    }
    for variant, texture_name in enumerate(data["eyes"]):
        for eye_name, eye_rel in eye_paths.items():
            eye_obj = MeshParser().parse_file(str(mesh(eye_rel)))[0]
            eye_attributes, eye_indices = add_geometry(eye_obj, list(eye_obj["vertex_data"]), list(eye_obj.get("normals", [])))
            eye_material = add_material(
                f"eyes_{variant}_{eye_name}",
                f"head/eye/tex_{texture_name}_eye_c.dds",
                [1, 1, 1, 1],
                "MASK",
                True,
            )
            add_mesh_node(f"eyes_{variant}_{eye_name}", eye_attributes, eye_indices, eye_material, 1.012, variant == 0)

    mouth_path = mesh("basemodel/mouth.mesh")
    mouth_obj = MeshParser().parse_file(str(mouth_path))[0]
    mouth_attributes, mouth_indices = add_geometry(mouth_obj, list(mouth_obj["vertex_data"]), list(mouth_obj.get("normals", [])))
    for variant, texture_name in enumerate(data["mouths"]):
        mouth_material = add_material(
            f"mouth_{variant}",
            f"head/mouth/tex_{texture_name}_mouth_c.dds",
            [1, 1, 1, 1],
            "MASK",
            True,
        )
        add_mesh_node(f"mouth_{variant}", mouth_attributes, mouth_indices, mouth_material, 1.013, variant == 0)

    for variant, (hair_mesh_rel, hair_texture_rel) in enumerate(data["hairstyles"]):
        hair_obj = MeshParser().parse_file(str(mesh(hair_mesh_rel)))[0]
        hair_attributes, hair_indices = add_geometry(hair_obj, list(hair_obj["vertex_data"]), list(hair_obj.get("normals", [])))
        hair_material = add_material(f"hair_{variant}", hair_texture_rel, [1, 1, 1, 1], "MASK", True)
        add_mesh_node(f"hair_{variant}", hair_attributes, hair_indices, hair_material, 1.0, variant == 0)

    for variant, parts in enumerate(data["belt_accessories"]):
        for part_index, (part_mesh, part_texture) in enumerate(parts):
            parser = MeshParser()
            obj = parser.parse_file(str(mesh(part_mesh)))[0]
            positions, normals = pose_arms(obj, parser.obj_names)
            attributes, indices = add_geometry(obj, positions, normals)
            material = add_material(f"belt_{variant}_{part_index}", part_texture, [1, 1, 1, 1], "MASK", True)
            add_mesh_node(f"accessory_{variant}_{part_index}", attributes, indices, material, 1.0, variant == 0)

    for part_index, (part_mesh, part_texture) in enumerate(data["fixed_parts"]):
        parser = MeshParser()
        obj = parser.parse_file(str(mesh(part_mesh)))[0]
        positions, normals = pose_arms(obj, parser.obj_names)
        attributes, indices = add_geometry(obj, positions, normals)
        material = add_material(f"outfit_armor_{part_index}", part_texture, [1, 1, 1, 1], "MASK", True)
        add_mesh_node(f"outfit_armor_{part_index}", attributes, indices, material)

    for variant, headwear_data in enumerate(data["headwear"]):
        if headwear_data is None:
            continue
        headwear_mesh, headwear_texture = headwear_data
        headwear_obj = MeshParser().parse_file(str(mesh(headwear_mesh)))[0]
        headwear_attributes, headwear_indices = add_geometry(
            headwear_obj,
            list(headwear_obj["vertex_data"]),
            list(headwear_obj.get("normals", [])),
        )
        headwear_material = add_material(
            f"headwear_{variant}",
            headwear_texture,
            [1, 1, 1, 1],
            "MASK",
            True,
            0.25,
            0.55,
        )
        add_mesh_node(f"headwear_{variant}", headwear_attributes, headwear_indices, headwear_material, 1.015, variant == 0)

    for variant, accessory_data in enumerate(data["accessories"]):
        if accessory_data is None:
            continue
        accessory_mesh, accessory_texture = accessory_data
        accessory_obj = MeshParser().parse_file(str(mesh(accessory_mesh)))[0]
        accessory_attributes, accessory_indices = add_geometry(
            accessory_obj,
            list(accessory_obj["vertex_data"]),
            list(accessory_obj.get("normals", [])),
        )
        accessory_material = add_material(
            f"accessory_{variant}",
            accessory_texture,
            [1, 1, 1, 1],
            "MASK",
            True,
            0.15,
            0.62,
        )
        add_mesh_node(f"accessory_{variant}", accessory_attributes, accessory_indices, accessory_material, 1.016, False)

    bin_name = f"{character_name}.bin"
    document = {
        "asset": {"version": "2.0", "generator": "AvatarStar layered character exporter"},
        "scene": 0,
        "scenes": [{"name": character_name, "nodes": list(range(len(nodes)))}],
        "nodes": nodes,
        "meshes": meshes,
        "materials": materials,
        "textures": textures,
        "images": images,
        "samplers": [{"magFilter": 9729, "minFilter": 9987, "wrapS": 10497, "wrapT": 10497}],
        "accessors": accessors,
        "bufferViews": views,
        "buffers": [{"uri": bin_name, "byteLength": len(binary)}],
    }
    mesh_node_count = len(nodes)
    skin_index, _ = add_rig(document, binary, bones)
    for node in nodes[:mesh_node_count]:
        node["skin"] = skin_index
    document["buffers"][0]["byteLength"] = len(binary)
    (destination / bin_name).write_bytes(binary)
    (destination / f"{character_name}.gltf").write_text(
        json.dumps(document, ensure_ascii=False, separators=(",", ":")),
        encoding="utf-8",
    )
    print(f"Exported {character_name}: {len(nodes)} nodes, {len(images)} textures")


def main() -> None:
    from prepare_creation_assets import character_profiles

    for name, data in character_profiles(CHARACTERS).items():
        export_character(name, data)


if __name__ == "__main__":
    main()
