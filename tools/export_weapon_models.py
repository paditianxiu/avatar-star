#!/usr/bin/env python3
"""Export the twelve original weapons, shared avatar motion and weapon motion."""
from __future__ import annotations

import json
import re

import numpy as np
from PIL import Image

from export_character_models import GAME_CACHE, OUTPUT, MeshParser
from source_animation import (accessor, read_skeleton, read_animation, add_rig,
                              add_skin_attributes, add_animation, add_animation_tracks, save_gltf)

WEAPONS = ["smg", "shotgun", "bow", "pistol", "sniperrifle", "knives", "grenade", "rpg",
           "machinegun", "grenadelauncher", "sprayer", "crossbow"]


def new_document(name):
    return {"asset": {"version": "2.0", "generator": "AvatarStar original mesh and motion exporter"},
            "scene": 0, "scenes": [{"name": name, "nodes": []}], "nodes": [], "meshes": [],
            "materials": [], "images": [], "textures": [], "accessors": [], "bufferViews": [],
            "samplers": [{"magFilter": 9729, "minFilter": 9987}]}


def add_mesh(document, binary, obj, name, bones, skin, material=None, fallback="Gun_RV"):
    attrs = {"POSITION": accessor(document, binary, obj["vertex_data"], "VEC3", target=34962),
             "NORMAL": accessor(document, binary, obj["normals"], "VEC3", target=34962),
             "TEXCOORD_0": accessor(document, binary, [(u, 1-v) for u, v in obj["uvs"]], "VEC2", target=34962)}
    attrs.update(add_skin_attributes(document, binary, obj, obj["bone_names"], bones, fallback=fallback))
    indices = accessor(document, binary, [i for face in obj["faces_data"] for i in face], "SCALAR", 5125, 34963)
    primitive = {"attributes": attrs, "indices": indices}
    if material is not None:
        primitive["material"] = material
    document["meshes"].append({"name": name, "primitives": [primitive]})
    document["scenes"][0]["nodes"].append(len(document["nodes"]))
    document["nodes"].append({"name": name, "mesh": len(document["meshes"])-1, "skin": skin})


def weapon_info(name):
    resource_name = name if "_" in name else f"{name}_01"
    script = (GAME_CACHE / f"weapon/{resource_name}.lua").read_text(errors="replace")
    skeleton = re.search(r'weapon.skeleton\s*=\s*"([^"]+)"', script)[1]
    animation_set = re.search(r'weapon.animation_set\s*=\s*"([^"]+)"', script)[1]
    parts = re.findall(r'weapon:SetMesh\("([^"]+)",\s*"([^"]+)"', script)
    return skeleton, animation_set, parts


def paired_hand_tracks(path):
    """Express each character hand socket in the avatar root's coordinate space.

    Shield prop_L/prop_R tracks are absolute hand poses, unlike single-hand guns.
    Older shields only have a combat idle prop clip, so the character's matching
    menu/equip sockets also supply the missing prop motion for those variants.
    """
    bones = read_skeleton(GAME_CACHE / "skeleton/basemodel.skel")
    source = read_animation(path)
    count = max(map(len, source.values()))
    result = {}
    for side in ("L", "R"):
        index = next(i for i, bone in enumerate(bones) if bone["name"] == "handweapon_" + side.lower())
        chain = []
        while index >= 0 and bones[index]["name"] != "root":
            chain.append(bones[index])
            index = bones[index]["parent"]
        position = np.zeros((count, 3))
        rotation = np.tile([0., 0., 0., 1.], (count, 1))
        for bone in reversed(chain):
            frames = source.get(bone["name"])
            if frames is None:
                frames = np.tile(bone["translation"] + bone["rotation"], (count, 1))
            frames = frames[np.minimum(np.arange(count), len(frames) - 1)]
            xyz, w = rotation[:, :3], rotation[:, 3:]
            local_position, local_rotation = frames[:, :3], frames[:, 3:]
            position += local_position + 2 * np.cross(xyz, np.cross(xyz, local_position) + w * local_position)
            rotation = np.column_stack((w * local_rotation[:, :3] + local_rotation[:, 3:] * xyz
                                         + np.cross(xyz, local_rotation[:, :3]),
                                         w[:, 0] * local_rotation[:, 3] - np.sum(xyz * local_rotation[:, :3], axis=1)))
            rotation /= np.linalg.norm(rotation, axis=1)[:, None]
        result["prop_" + side] = np.column_stack((position, rotation))
    return result


def export_weapon(name):
    skeleton_path, animation_set, parts = weapon_info(name)
    bones = read_skeleton(GAME_CACHE / skeleton_path.lstrip("/"))
    paired_grip = {"prop_L", "prop_R"}.issubset(bone["name"] for bone in bones)
    document, binary = new_document(name), bytearray()
    skin, bone_nodes = add_rig(document, binary, bones)
    target = OUTPUT / "weapons" / name
    target.mkdir(parents=True, exist_ok=True)
    textures = {}
    source_meshes = []
    for part, mesh_rel in parts:
        # Use the exact assembled receiver/magazine resources from the weapon Lua.
        parser = MeshParser()
        source = GAME_CACHE / "mesh/weapon" / mesh_rel
        objects = parser.parse_file(str(source))
        source_meshes.append(str(source.relative_to(GAME_CACHE)).replace("\\", "/"))
        for index, obj in enumerate(objects):
            texture_rel = obj["colormap"]["colormap"]["path"]
            # Textureless helper surfaces in the original mesh are VFX markers.
            if not texture_rel:
                continue
            texture_path = GAME_CACHE / texture_rel.lstrip("/")
            if texture_path not in textures:
                filename = texture_path.stem + ".png"
                # Source alpha contains surface information, not transparent holes.
                Image.open(texture_path).convert("RGB").save(target / filename)
                image_index = len(document["images"])
                document["images"].append({"uri": filename})
                document["textures"].append({"source": image_index, "sampler": 0})
                document["materials"].append({"name": texture_path.stem, "doubleSided": True,
                    "pbrMetallicRoughness": {"baseColorTexture": {"index": image_index},
                                             "metallicFactor": 0.18, "roughnessFactor": 0.62}})
                textures[texture_path] = len(document["materials"])-1
            add_mesh(document, binary, obj, f"OriginalWeapon_{part}_{index}", bones, skin, textures[texture_path], fallback="Gun_MZ" if part == "mz" else "Gun_RV")
    directory = GAME_CACHE / f"animation/prop/thirdperson/male/{animation_set}"
    clips = {}
    socket_clips = {}
    for clip, source_name in [("hold", "idlemenu"), ("equip", "change")]:
        path = directory / f"{source_name}.anim"
        if clip == "hold" and not path.exists():
            path = directory / "idle.anim"
        if paired_grip:
            character_directory = GAME_CACHE / f"animation/character/thirdperson/male/{animation_set}"
            character_path = character_directory / ("stdidlemenu.anim" if clip == "hold" else "stdchange.anim")
            if not character_path.exists():
                character_path = character_directory / ("stdidle.anim" if clip == "hold" else "stdchange2.anim")
            tracks = read_animation(path) if path.exists() else {}
            # Keep the source chain/gear motion, and drive both grips from the
            # exact character clip instead of applying a second right-hand pose.
            tracks.update(paired_hand_tracks(character_path))
            add_animation_tracks(document, binary, clip, tracks, bone_nodes)
            socket_clips[clip] = str(character_path.relative_to(GAME_CACHE)).replace("\\", "/")
        elif path.exists():
            add_animation(document, binary, clip, path, bone_nodes)
        if path.exists():
            clips[clip] = str(path.relative_to(GAME_CACHE)).replace("\\", "/")
    save_gltf(document, binary, target / f"{name}.gltf")
    print(f"Exported {name}: {len(document['meshes'])} original parts, {len(bones)} joints")
    return {"scene": f"res://assets/models/weapons/{name}/{name}.gltf", "animation_set": animation_set,
            "socket": "root" if paired_grip else "handweapon_r",
            "source_meshes": source_meshes, "source_animations": clips,
            **({"source_socket_animations": socket_clips} if paired_grip else {})}


def export_avatar_motion(catalog):
    document, binary = new_document("AvatarMotion"), bytearray()
    bones = read_skeleton(GAME_CACHE / "skeleton/basemodel.skel")
    skin, bone_nodes = add_rig(document, binary, bones)
    # A real skinned surface ensures Godot imports a Skeleton3D with all tracks.
    obj = MeshParser().parse_file(str(GAME_CACHE / "mesh/character/thirdperson/avatar/basemodel/body01.mesh"))[0]
    add_mesh(document, binary, obj, "MotionReference", bones, skin)
    add_animation(document, binary, "idle", GAME_CACHE / "animation/character/avatar/idlea.anim", bone_nodes)
    for name, info in catalog.items():
        directory = GAME_CACHE / f"animation/character/thirdperson/male/{info['animation_set']}"
        for clip, source_name in [("hold", "stdidlemenu"), ("equip", "stdchange")]:
            add_animation(document, binary, f"{name}_{clip}", directory / f"{source_name}.anim", bone_nodes)
    save_gltf(document, binary, OUTPUT / "animations/avatar_motion.gltf")
    head = next(i for i, bone in enumerate(bones) if bone["name"] == "head")
    from source_animation import bind_matrices
    (OUTPUT / "animations/rig.json").write_text(json.dumps({"head_bind": bind_matrices(bones)[head].T.reshape(16).tolist()}))
    print(f"Exported shared avatar motion: {len(document['animations'])} clips")


def main():
    catalog = {name: export_weapon(name) for name in WEAPONS}
    export_avatar_motion(catalog)
    (OUTPUT / "weapons/catalog.json").write_text(json.dumps(catalog, ensure_ascii=False, indent=2), encoding="utf-8")


if __name__ == "__main__":
    main()
