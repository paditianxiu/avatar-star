"""Export every playable weapon variant, using the original Lua assembly."""
from pathlib import Path
import json
import re
from PIL import Image
from export_weapon_models import GAME_CACHE, OUTPUT, WEAPONS, export_weapon, new_document, add_mesh
from export_character_models import MeshParser
from source_animation import read_skeleton, add_rig, add_animation, save_gltf

ROOT = Path(__file__).resolve().parents[1]
NAMES = dict(zip(WEAPONS + ["shield", "stick"], ["冲锋枪", "霰弹枪", "复合弓", "手枪", "狙击枪", "短刀", "手雷", "火箭筒", "机枪", "榴弹发射器", "喷雾器", "生化弩", "盾牌", "近战武器"]))


def main():
    catalog_path = OUTPUT / "weapons/catalog.json"
    catalog = json.loads(catalog_path.read_text(encoding="utf-8"))
    inventory, animations, errors = [], {}, []
    for family in NAMES:
        for source in sorted((GAME_CACHE / "weapon").glob(family + "_*.lua")):
            key = source.stem
            if not re.fullmatch(r"[a-z]+_(?:\d+|sh\d+)", key):
                continue
            text = source.read_text(errors="replace")
            match = re.search(r'weapon.icon\s*=\s*texture\("([^"]+)"', text)
            if not match:
                continue
            icon_source = GAME_CACHE / match[1].lstrip("/")
            if not icon_source.exists():
                errors.append((key, "missing icon"))
                continue
            try:
                if key == family + "_01" and family in catalog:
                    info = dict(catalog[family])
                elif key in catalog and Path(catalog[key]["scene"].replace("res://", str(ROOT) + "/")).exists():
                    info = catalog[key]
                else:
                    info = export_weapon(key)
                motion = info["animation_set"]
                # The shared avatar skeleton owns these tracks; variants reuse its clips.
                info["motion_key"] = motion
                info["family"] = family
                catalog[key] = info
                animations[motion] = motion
                icon_target = ROOT / f"assets/lobby/weapons/{key}.png"
                icon_target.parent.mkdir(parents=True, exist_ok=True)
                Image.open(icon_source).convert("RGBA").save(icon_target)
                number = key.split("_", 1)[1]
                inventory.append({"id": key, "family": family, "name": f"{NAMES[family]} · {number.upper()}", "icon": f"res://assets/lobby/weapons/{key}.png"})
            except Exception as exc:
                errors.append((key, str(exc)))
                print("EXPORT ERROR", key, str(exc), flush=True)
    # Keep the existing twelve clip names and add source animation-set aliases.
    document, binary = new_document("AvatarMotion"), bytearray()
    bones = read_skeleton(GAME_CACHE / "skeleton/basemodel.skel")
    skin, bone_nodes = add_rig(document, binary, bones)
    obj = MeshParser().parse_file(str(GAME_CACHE / "mesh/character/thirdperson/avatar/basemodel/body01.mesh"))[0]
    add_mesh(document, binary, obj, "MotionReference", bones, skin)
    add_animation(document, binary, "idle", GAME_CACHE / "animation/character/avatar/idlea.anim", bone_nodes)
    clips = {key: info["animation_set"] for key, info in catalog.items() if key in WEAPONS}
    clips.update(animations)
    for key, motion in clips.items():
        directory = GAME_CACHE / f"animation/character/thirdperson/male/{motion}"
        for clip, source_name in [("hold", "stdidlemenu"), ("equip", "stdchange")]:
            path = directory / f"{source_name}.anim"
            if not path.exists():
                path = directory / ("stdidle.anim" if clip == "hold" else "stdchange2.anim")
            if not path.exists():
                path = GAME_CACHE / "animation/character/avatar/idlea.anim"
            add_animation(document, binary, f"{key}_{clip}", path, bone_nodes)
    save_gltf(document, binary, OUTPUT / "animations/avatar_motion.gltf")
    catalog_path.write_text(json.dumps(catalog, ensure_ascii=False, indent=2), encoding="utf-8")
    (ROOT / "assets/lobby/weapon_inventory.json").write_text(json.dumps(inventory, ensure_ascii=False, indent=2), encoding="utf-8")
    (ROOT / "artifacts/weapon-export-report.json").write_text(json.dumps({"count": len(inventory), "errors": errors}, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"INVENTORY EXPORT COMPLETE: {len(inventory)} weapons, {len(errors)} errors", flush=True)


if __name__ == "__main__":
    main()
