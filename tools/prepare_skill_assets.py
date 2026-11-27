"""Prepare the original profession skill artwork and Chinese descriptions."""
from pathlib import Path
import json
import re
import shutil
from PIL import Image
from prepare_lobby_assets import ROOT, CACHE, ZH, OUT, convert

SKILLS = {
    "guardian": [("cure", "Battlefield_Heal", True), ("shock", "Shockwave", True), ("vitals", "Achilles_Heel", False), ("rain", "Arrow_Shower", True), ("energy", "Healing_Beacon", True)],
    "assassin": [("latent", "Stealth", True), ("piercing", "Fatal_Shot", False), ("poison", "Poison_Pierce", False), ("spurt", "Deadly_Sprint", True), ("snare", "Trap", True)],
    "gunner": [("shield", "Shield", True), ("gallop", "Haste", True), ("tenacity", "Perseverance", False), ("heavy", "Blitzkrieg", False), ("transfer", "Damage_Converter", False)],
    "biochemist": [("conduction", "shengmingchuandao", True), ("suckblood", "shengmingchouqu", False), ("plague", "wenyichuanbo", False), ("gasbomb", "duqidan", False), ("overreaction", "guojifanying", True)],
}


def main():
    text = (ZH / "scripts/game_text.lua").read_text(encoding="utf-8")
    strings = {k: json.loads('"' + v + '"') for k, v in re.findall(r'(\w+)\s*=\s*"((?:\\.|[^"\\])*)"', text)}
    folder = OUT / "skills"
    folder.mkdir(exist_ok=True)

    def icon(name):
        target = folder / (name + ".png")
        source = CACHE / f"ui/skinf/lobby/{name}.tga"
        Image.open(source).convert("RGBA").save(target)
        return "res://assets/lobby/skills/" + target.name

    catalog = {"initial_points": 15, "max_level": 5, "classes": {}, "dungeon": []}
    for job, entries in SKILLS.items():
        catalog["classes"][job] = []
        for order, (resource, key, active) in enumerate(entries):
            description = strings.get(f"tips_abilities_{key}_Desc_01", strings.get(f"tips_abilities_{key}_a1", ""))
            assert description, resource
            catalog["classes"][job].append({"id": resource, "class": job, "name": strings[f"id_datalist_{key}_01"], "active": active, "sort_order": order, "icon": icon(resource), "disabled_icon": icon(resource + "_disabled"), "description": description})
    # These two rewards have identifiable icons and text in the cache. Their
    # acquisition/mastery state comes from the missing original server, so the
    # offline page presents their descriptions without fabricating unlocks.
    for resource, key in [("defenseup", "defense_up"), ("firehurt", "fire_revive")]:
        catalog["dungeon"].append({"id": resource, "name": strings[f"UI_common_{key}"], "active": False, "icon": icon(resource), "disabled_icon": icon(resource + "_disabled"), "description": strings[f"UI_common_{key}_desc"]})
    (OUT / "skills.json").write_text(json.dumps(catalog, ensure_ascii=False, indent=2), encoding="utf-8")
    skins = json.loads((OUT / "skins.json").read_text(encoding="utf-8"))
    source = (CACHE / "scripts/sys/skinF.lua").read_text(encoding="utf-8")
    for key in ["skill_type_select_background", "skill_type_select_button"]:
        body = re.search(r'^' + key + r'\s*=\s*Gui\.\w+\s*\{([^{}]+)\}', source, re.M)[1]
        entry = {}
        for state, rel, margins in re.findall(r'(\w+Image)\s*=\s*Gui.Image\("([^"]+)",\s*Vector4\(([^)]+)\)', body):
            entry[state] = {"path": convert(rel), "margins": [int(v.strip()) for v in margins.split(",")]}
        skins[key] = [entry]
    (OUT / "skins.json").write_text(json.dumps(skins, ensure_ascii=False, indent=2), encoding="utf-8")
    for level in range(1, 6):
        shutil.copy2(CACHE / f"audio/wav/ui/ability_point_lv{level}.wav", ROOT / f"assets/audio/ui/ability_point_lv{level}.wav")
    print("Prepared 20 profession skills, 2 dungeon descriptions and 5 skill point sounds")


if __name__ == "__main__":
    main()
