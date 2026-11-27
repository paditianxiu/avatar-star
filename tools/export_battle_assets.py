"""Export original map geometry, collision helpers and third-person combat clips.

Read-only against the unpacked game. Rooms share scene geometry when their Lua
scripts reference the same mesh; each keeps its own map image and environment.
"""
from __future__ import annotations

import json
import logging
import re
import shutil
from pathlib import Path

import numpy as np
from PIL import Image

from export_character_models import ROOT, GAME_CACHE, MeshParser
from export_weapon_models import new_document, add_mesh, paired_hand_tracks, weapon_info
from source_animation import accessor, add_rig, add_animation_tracks, read_skeleton, read_animation, save_gltf
from pdemodels.mesh_any.static_parser import StaticMeshParser

logging.disable(logging.CRITICAL)
OUT = ROOT / "assets/battle"
OUT.mkdir(parents=True, exist_ok=True)
original_colormap = StaticMeshParser._read_colormap


def colormap_with_flags(self, stream, start, end):
    result = original_colormap(self, stream, start, end)
    raw = stream[start:end]
    result["physics_only"] = b"s_physic" in raw
    result["sky"] = b"sky" in raw.lower()
    return result


StaticMeshParser._read_colormap = colormap_with_flags


def convert_texture(path, destination):
    if not destination.exists():
        destination.parent.mkdir(parents=True, exist_ok=True)
        Image.open(path).convert("RGBA").save(destination)


def export_scene(relative):
    destination = OUT / "maps" / relative.replace("/", "_").replace(".mesh", "")
    target = destination / "map.gltf"
    if target.exists() and json.loads(target.read_text()).get("asset", {}).get("extras", {}).get("battle_export_version") == 2:
        return "res://" + target.relative_to(ROOT).as_posix()
    destination.mkdir(parents=True, exist_ok=True)
    objects = MeshParser().parse_file(str(GAME_CACHE / "mesh/scene" / relative))
    document, binary = new_document(relative), bytearray()
    document["asset"]["extras"] = {"battle_export_version": 2}
    textures = {}
    for index, obj in enumerate(objects):
        metadata = obj["colormap"]
        texture_rel = metadata["colormap"]["path"]
        physics = metadata.get("physics_only", False)
        # Surfaces without a color map are invisible engine helpers.
        physics = physics or not texture_rel
        # Reflection cube maps also contain 'sky'; only the color map identifies
        # sky geometry. Treating reflection maps as sky removes building physics.
        sky = "sky" in Path(texture_rel).stem.lower()
        foliage = any(word in texture_rel.lower() for word in ("plant", "grass", "treeleaf", "leaf", "flower"))
        primitive = {"attributes": {
            "POSITION": accessor(document, binary, obj["vertex_data"], "VEC3", target=34962),
            "NORMAL": accessor(document, binary, obj["normals"], "VEC3", target=34962),
            "TEXCOORD_0": accessor(document, binary, [(u, 1-v) for u, v in obj["uvs"]], "VEC2", target=34962)},
            "indices": accessor(document, binary, np.asarray(obj["faces_data"]).reshape(-1), "SCALAR", 5125, 34963)}
        if texture_rel and not physics:
            source = GAME_CACHE / texture_rel.lstrip("/")
            if source not in textures:
                filename = source.stem + ".png"
                convert_texture(source, destination / filename)
                image_id = len(document["images"])
                document["images"].append({"uri": filename})
                document["textures"].append({"source": image_id, "sampler": 0})
                material = {"name": source.stem, "doubleSided": True,
                            "pbrMetallicRoughness": {"baseColorTexture": {"index": image_id}, "metallicFactor": 0, "roughnessFactor": 1}}
                if foliage:
                    material.update(alphaMode="MASK", alphaCutoff=0.4)
                if sky:
                    material["extensions"] = {"KHR_materials_unlit": {}}
                    document["extensionsUsed"] = ["KHR_materials_unlit"]
                document["materials"].append(material)
                textures[source] = len(document["materials"])-1
            primitive["material"] = textures[source]
        name = ("Collision_" if physics else "Sky_" if sky else "Foliage_" if foliage else "World_") + str(index)
        document["meshes"].append({"name": name, "primitives": [primitive]})
        document["scenes"][0]["nodes"].append(len(document["nodes"]))
        document["nodes"].append({"name": name, "mesh": len(document["meshes"])-1})
    save_gltf(document, binary, target)
    print(f"Map {relative}: {len(objects)} meshes", flush=True)
    return "res://" + target.relative_to(ROOT).as_posix()


def vector(script, call, fallback):
    match = re.search(r"level:" + call + r"\(([^)]+)\)", script)
    return [float(v) for v in match[1].split(",")] if match else fallback


def export_maps():
    catalog = json.loads((ROOT / "assets/lobby/room_maps.json").read_text(encoding="utf-8"))
    maps = {item["id"]: item for mode in catalog["modes"].values() for item in mode}
    result = {}
    for key, info in maps.items():
        script_path = GAME_CACHE / "mesh/scene" / key / "script.lua"
        if not script_path.exists():
            print(f"Missing map script {key}", flush=True)
            continue
        script = script_path.read_text(errors="replace")
        refs = re.findall(r'level:AddMesh\("([^"]+)"', script)
        if not refs:
            continue
        scenes = [export_scene(ref) for ref in refs]
        map_texture = re.search(r'level:SetMapTexture\("([^"]+)"', script)
        minimap = ""
        if map_texture and (GAME_CACHE / map_texture[1]).exists():
            target = OUT / "minimaps" / (key + ".png")
            convert_texture(GAME_CACHE / map_texture[1], target)
            minimap = "res://" + target.relative_to(ROOT).as_posix()
        # Preserve source exclusion volumes, including outer kill boundaries.
        dead = [[float(x) for x in re.findall(r"[-\d.eE]+", a + "," + b)]
                for a, b in re.findall(r"level:AddDeadAABB\(Vector3\(([^)]+)\),\s*Vector3\(([^)]+)\)", script)]
        result[key] = {**info, "scenes": scenes, "minimap": minimap,
                       "map_info": vector(script, "SetMapInfo", [0,0,120,120,1,1]),
                       "camera": vector(script, "SetCameraPosition", [0,10,0]),
                       "sun": vector(script, "SetSunDirection", [0.4,0.6,0.7]),
                       "dead_zones": dead, "source": str(script_path)}
    (OUT / "maps.json").write_text(json.dumps(result, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"Prepared {len(result)}/{len(maps)} selectable maps", flush=True)


CLIPS = {"idle": "stdweaponidle", "aim_idle": "stdidle", "forward": "stdrunforward", "back": "stdrunback",
         "left": "stdrunleft", "right": "stdrunright", "jump": "stdjumpup",
         "fall": "stdjumpdown", "shoot": "stdshoot", "reload": "stdreload",
         "switch": "stdchange", "melee_1": "stdshoot1", "melee_2": "stdshoot2", "melee_3": "stdshoot3"}


def export_motion():
    catalog = json.loads((ROOT / "assets/models/weapons/catalog.json").read_text())
    sets = {info["animation_set"]: key for key, info in catalog.items()}
    bones = read_skeleton(GAME_CACHE / "skeleton/basemodel.skel")
    reference = MeshParser().parse_file(str(GAME_CACHE / "mesh/character/thirdperson/avatar/basemodel/body01.mesh"))[0]
    result = {}
    for animation_set, weapon in sets.items():
        folder = OUT / "motion" / animation_set
        folder.mkdir(parents=True, exist_ok=True)
        document, binary = new_document(animation_set), bytearray()
        skin, nodes = add_rig(document, binary, bones)
        add_mesh(document, binary, reference, "MotionReference", bones, skin)
        directory = GAME_CACHE / "animation/character/thirdperson/male" / animation_set
        source_clips = {}
        for key, filename in CLIPS.items():
            if key.startswith("melee_") and not animation_set.startswith(("knives", "shield", "stick")):
                continue
            candidates = [directory / (filename + ".anim")]
            if key == "idle":
                candidates += [directory / "stdidlemenu.anim", directory / "stdidle.anim"]
            if key == "shoot":
                candidates += sorted(directory.glob("stdshoot*.anim"))
                candidates += sorted(directory.glob("stdattack*.anim"))
            if key == "switch":
                candidates += [directory / "stdchange_an.anim", directory / "stdchange2.anim"]
                # These two melee sets have no source change clip. Use the
                # original common melee draw instead of freezing in a hold pose.
                candidates += [directory.parent / "knives_01/stdchange.anim"]
            path = next((p for p in candidates if p.exists()), None)
            if path is None:
                continue
            tracks = read_animation(path)
            # Locomotion uses CharacterBody3D; remove source root translation.
            if "root" in tracks:
                tracks["root"][:, :3] = bones[0]["translation"]
            add_animation_tracks(document, binary, key, tracks, nodes)
            source_clips[key] = path
        save_gltf(document, binary, folder / "avatar.gltf")
        skeleton_rel, _, _ = weapon_info(weapon)
        prop_bones = read_skeleton(GAME_CACHE / skeleton_rel.lstrip("/"))
        prop_doc, prop_bin = new_document("PropMotion"), bytearray()
        prop_skin, prop_nodes = add_rig(prop_doc, prop_bin, prop_bones)
        # Tiny skinned reference ensures the importer retains every prop bone.
        dummy = {"vertex_data": [[0,0,0],[0.001,0,0],[0,0.001,0]], "normals": [[0,0,1]]*3,
                 "uvs": [[0,0]]*3, "faces_data": [[0,1,2]], "bone_names": [prop_bones[0]["name"]]}
        add_mesh(prop_doc, prop_bin, dummy, "PropReference", prop_bones, prop_skin, fallback=prop_bones[0]["name"])
        prop_dir = GAME_CACHE / "animation/prop/thirdperson/male" / animation_set
        for key, char_path in source_clips.items():
            filename = char_path.stem.removeprefix("std")
            path = prop_dir / (filename + ".anim")
            if not path.exists():
                path = prop_dir / (char_path.stem + ".anim")
            tracks = read_animation(path) if path.exists() else {}
            if {"prop_L", "prop_R"}.issubset(prop_nodes):
                tracks.update(paired_hand_tracks(char_path))
            if tracks:
                add_animation_tracks(prop_doc, prop_bin, key, tracks, prop_nodes)
        if prop_doc.get("animations"):
            save_gltf(prop_doc, prop_bin, folder / "prop.gltf")
        result[animation_set] = {"avatar": "res://" + (folder / "avatar.gltf").relative_to(ROOT).as_posix(),
                                  "prop": "res://" + (folder / "prop.gltf").relative_to(ROOT).as_posix() if prop_doc.get("animations") else "",
                                  "sources": {key: path.relative_to(GAME_CACHE).as_posix() for key, path in source_clips.items()}}
        print(f"Combat {animation_set}: {list(source_clips)}", flush=True)
    (OUT / "motion.json").write_text(json.dumps(result, indent=2), encoding="utf-8")
    export_melee_timing(catalog)


def export_melee_timing(catalog):
    timing = {}
    for weapon, info in catalog.items():
        if not info["animation_set"].startswith(("knives", "shield", "stick")):
            continue
        path = GAME_CACHE / "weapon" / (weapon + ".lua")
        if not path.exists():
            path = GAME_CACHE / "weapon" / (info["animation_set"] + ".lua")
        script = path.read_text(errors="replace")
        timing[weapon] = [float(match[1]) if (match := re.search(r"weapon.fire_time" + str(stage) + r"\s*=\s*([\d.]+)", script)) else 0.3
                          for stage in range(1, 4)]
    (OUT / "melee_timing.json").write_text(json.dumps(timing, indent=2), encoding="utf-8")


def export_audio():
    directory = GAME_CACHE / "audio/wav/weapon"
    for source in directory.glob("*.wav"):
        shutil.copy2(source, OUT / source.name)


def export_hud():
    names = ("skin_ingame_bg01_red", "skin_ingame_bg01_red02", "skin_ingame_heart_row",
             "skin_ingame_heart02", "skin_ingame_danyao_row", "skin_ingame_danyao_02",
             "skin_ingame_mod_bg01", "skin_ingame_tuanzhan", "skin_ingame_skill_bg",
             "skin_ingame_skill_bg_light", "small_map_mask02")
    for name in names:
        convert_texture(GAME_CACHE / "ui/ingamef" / (name + ".tga"), OUT / "hud" / (name + ".png"))
    for source in (GAME_CACHE / "ui/ingamef/weapon_ammo_icon").glob("*.tga"):
        convert_texture(source, OUT / "ammo_icons" / (source.stem + ".png"))
    icons = {}
    inventory = json.loads((ROOT / "assets/lobby/weapon_inventory.json").read_text(encoding="utf-8"))
    for item in inventory:
        source = GAME_CACHE / "weapon" / (item["id"] + ".lua")
        if not source.exists():
            continue
        match = re.search(r'weapon.ammo_icon\s*=\s*texture\("([^"]+)"', source.read_text(errors="replace"))
        if not match:
            continue
        texture = GAME_CACHE / match[1].lstrip("/")
        target = OUT / "ammo_icons" / (texture.stem.lower() + ".png")
        convert_texture(texture, target)
        icons[item["id"]] = "res://" + target.relative_to(ROOT).as_posix()
    (OUT / "ammo_icons.json").write_text(json.dumps(icons, indent=2), encoding="utf-8")


if __name__ == "__main__":
    export_maps()
    export_motion()
    export_audio()
    export_hud()
