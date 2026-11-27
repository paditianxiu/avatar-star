"""Copy original page music, UI cues, weapon swap/reload and map ambience."""
from pathlib import Path
import json
import re
import shutil

ROOT = Path(__file__).resolve().parents[1]
CACHE = Path(r"C:/Game/Remake-Game/game-source/AvatarStar_cache")
OUT = ROOT / "assets/audio"
SWAPS = {"smg": "smg_swap_mono", "shotgun": "shotgun_swap_mono", "bow": "bow_swap",
         "pistol": "pistol_swap_mono", "sniperrifle": "sniper_swap_mono", "sniper": "sniper_swap_mono",
         "knives": "knife_swap_mono", "knife": "knife_swap_mono", "grenade": "grenade_swap_mono",
         "rpg": "rocket_swap_sh_mono", "rocket": "rocket_swap_sh_mono", "machinegun": "machine_swap_mono",
         "machine": "machine_swap_mono", "grenadelauncher": "sb-at_grenlauncher-swap",
         "grenlauncher": "sb-at_grenlauncher-swap", "sprayer": "sb-at_sprayer-swap",
         "crossbow": "sb-at_crossbow-swap", "shield": "shield_swap_mono", "stick": "knife_swap_mono"}
RELOADS = {"smg": "reload_guardian_smg_1b", "shotgun": "reload_guardian_shotgun",
           "machinegun": "reload_heavy_mg_1a", "rpg": "reload_heavy_rpg_1a",
           "pistol": "reload_ranger_pistol_1a", "sniperrifle": "reload_ranger_sniper_1a",
           "grenadelauncher": "sb-at_grenlauncher-reload", "sprayer": "sb-at_sprayer-reload"}


def copy(source, target):
    target.parent.mkdir(parents=True, exist_ok=True)
    if not target.exists():
        shutil.copy2(source, target)
    return "res://" + target.relative_to(ROOT).as_posix()


def main():
    for source in (CACHE / "audio/wav/music").glob("*.wav"):
        copy(source, OUT / "music" / source.name)
    ui_names = ["char_select", "char_change", "inventory", "menu1st_3", "menu2nd_3",
                "menu3rd", "roomenter", "roomhover", "game_launch", "weapon_put", "cancel",
                "ui-bu_fortresstone_se1"]
    for name in ui_names:
        copy(CACHE / "audio/wav/ui" / (name + ".wav"), OUT / "ui" / (name + ".wav"))
    inventory = json.loads((ROOT / "assets/lobby/weapon_inventory.json").read_text(encoding="utf-8"))
    weapons = {}
    for item in inventory:
        text = (CACHE / "weapon" / (item["id"] + ".lua")).read_text(errors="replace")
        match = re.search(r'weapon.sound_name\s*=\s*"([^"]+)"', text)
        sound_name = match[1] if match else item["family"]
        swap = SWAPS.get(sound_name, SWAPS[item["family"]])
        source = CACHE / "audio/wav/weapon" / (swap + ".wav")
        swap_path = copy(source, ROOT / "assets/battle" / source.name)
        reload = RELOADS.get(item["family"], "")
        reload_path = ""
        if reload:
            source = CACHE / "audio/wav/weapon" / (reload + ".wav")
            reload_path = copy(source, ROOT / "assets/battle" / source.name)
        weapons[item["id"]] = {"swap": swap_path, "reload": reload_path, "source_sound_name": sound_name}
    (OUT / "weapon_audio.json").write_text(json.dumps(weapons, indent=2), encoding="utf-8")
    ambience = {}
    maps = json.loads((ROOT / "assets/battle/maps.json").read_text(encoding="utf-8"))
    for key in maps:
        script = (CACHE / "mesh/scene" / key / "script.lua").read_text(errors="replace")
        match = re.search(r'level:SetAmbienceAudio\("([^"]+)"', script)
        if match:
            source = CACHE / "audio/wav/ambience" / (match[1].split("/")[-1] + ".wav")
            if source.exists():
                ambience[key] = copy(source, OUT / "ambience" / source.name)
    (OUT / "map_ambience.json").write_text(json.dumps(ambience, indent=2), encoding="utf-8")
    print(f"Prepared page music/UI, {len(weapons)} weapon sounds, {len(ambience)} map ambience entries")


if __name__ == "__main__":
    main()
