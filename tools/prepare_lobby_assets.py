"""Convert original lobby skins, music and every playable weapon icon."""
from pathlib import Path
import json
import re
import shutil
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
CACHE = Path(r"C:\Game\Remake-Game\game-source\AvatarStar_cache")
ZH = CACHE.with_name("AvatarStar_zh_cn_cache")
OUT = ROOT / "assets/lobby"
OUT.mkdir(parents=True, exist_ok=True)


def convert(rel):
    source = ZH / rel.lstrip("/")
    if not source.exists():
        source = CACHE / rel.lstrip("/")
    if not source.exists():
        return ""
    target = OUT / (source.stem.lower() + ".png")
    if not target.exists():
        Image.open(source).convert("RGBA").save(target)
    return "res://assets/lobby/" + target.name


def main():
    text = (CACHE / "scripts/sys/skinF.lua").read_text(encoding="utf-8", errors="replace")
    groups = list(re.finditer(r"^(\w+)\s*=", text, re.M))
    skins = {}
    for index, match in enumerate(groups):
        key = match[1]
        if not key.startswith(("lobbyMain_", "personalInfo_", "select_character_", "avatar_mian_", "level_number_", "skin_playgame_", "openBox_", "gainGoods_")) and key not in {
                "game_background", "themeMode_btn", "battle_004", "battle_005", "battle_012", "battle_013", "battle_020", "battle_026", "battle_033", "SkinStartGame", "page_001", "page_002", "renew_button", "select_box_btn", "lookInfo_002", "skill_type_select_background", "skill_type_select_button"}:
            continue
        body = text[match.end():groups[index + 1].start() if index + 1 < len(groups) else len(text)]
        entries = []
        for block in re.finditer(r"Gui\.(?:ControlSkin|ButtonSkin|ListItemSkin|HeaderSkin|ScrollableControlSkin)\s*\{([^{}]+)\}", body, re.S):
            entry = {}
            for state, rel, margins in re.findall(r'(\w+Image)\s*=\s*Gui.Image\("([^"]+)",\s*Vector4\(([^)]+)\)', block[1]):
                path = convert(rel)
                if path:
                    entry[state] = {"path": path, "margins": [int(v.strip()) for v in margins.split(",")]}
            if entry:
                entries.append(entry)
        if entries:
            skins[key] = entries
    for key, source in {"room_textbox": "Gui.Textbox", "room_combo": "Gui.ComboBox", "room_checkbox": "Gui.CheckBox", "room_map_card": "Gui.PictureMapInBrowser0", "room_button": "Gui.Button", "room_page_index": "NewPagesBar.IndexBtn", "item_menu": "Gui.Menu"}.items():
        block = re.search(r'Style\("' + re.escape(source) + r'"\)\s*\{\s*Skin\s*=\s*Gui\.\w+\s*\{([^{}]*)\}', text, re.S)[1]
        entry = {}
        for state, rel, margins in re.findall(r'(\w+(?:Image|Frame))\s*=\s*Gui.Image\("([^"]+)",\s*Vector4\(([^)]+)\)', block):
            path = convert(rel)
            if path:
                entry[state] = {"path": path, "margins": [int(v.strip()) for v in margins.split(",")]}
        skins[key] = [entry]
    (OUT / "skins.json").write_text(json.dumps(skins, ensure_ascii=False, indent=2), encoding="utf-8")
    for name in ["skin_windowtop_background01_02", "skin_windowtop_background03_under", "skin_common_background20", "skin_common_background20_2", "skin_common_background20_3", "skin_avatarbg", "skin_windowtop_headbg"]:
        rel = f"ui/skinf/{name}.tga"
        if not (CACHE / rel).exists():
            rel = f"ui/skinf/levellobby/{name}.tga"
        convert(rel)
    for name in ["skin_menu_info", "skin_menu_guild", "skin_menu_mission", "skin_menu_enhance", "skin_menu_shop", "skin_menu_avatar", "skin_menu_auction", "skin_menu_lottery", "skin_button_icon_plus", "skin_button_icon_minus"]:
        convert(f"ui/skinf/{name}.tga")
    for name in ["skin_playgame_bg26", "skin_playgame_bg29", "skin_playgame_bg37", "skin_button_icon_newroom", "skin_button_icon_enter", "skin_button_icon_back", "skin_lianxisai_icon01", "skin_button_icon_invite", "skin_button_icon_roomsetup", "skin_button_icon_start", "skin_room_icon_host", "skin_number_red", "skin_number_blue"]:
        convert(f"ui/skinf/{name}.tga")
    prepare_room_maps()
    for name in ["character_selection", "lobby"]:
        shutil.copy2(CACHE / f"audio/wav/music/{name}.wav", ROOT / f"assets/audio/{name}.wav")
    files = [p for p in OUT.glob("*.png") if any(word in p.stem for word in ["background", "chara", "windowtop", "pagebar", "tab01", "tab11", "menu", "icon0"]) and not any(word in p.stem for word in ["hover", "down", "disabled"])][:150]
    sheet = Image.new("RGB", (1080, ((len(files) + 5) // 6) * 125), "#41414a")
    draw = ImageDraw.Draw(sheet)
    for i, path in enumerate(files):
        icon = Image.open(path).convert("RGBA")
        dims = str(icon.size)
        icon.thumbnail((170, 85))
        x, y = (i % 6) * 180, (i // 6) * 125
        sheet.paste(icon, (x + (180-icon.width)//2, y), icon)
        draw.text((x+3,y+85), path.stem.replace("skin_common_", "").replace("skin_", ""), fill="white")
        draw.text((x+3,y+101), dims, fill="white")
    sheet.save(ROOT / "artifacts/lobby-skins.jpg")
    print(f"Prepared {len(skins)} skin groups and {len(list(OUT.glob('*.png')))} textures")


def prepare_room_maps():
    translations = (ZH / "scripts/game_text.lua").read_text(encoding="utf-8")
    names = {key: value for key, value in re.findall(r'\w+_(level\d+)\s*=\s*"([^"]+)"', translations)}
    # Modes are identified by the original mode badge baked into each preview.
    # Keep the reference screenshot's first team page: town, old town, night,
    # Aegean cape and space battlefield. Each mode has only compatible maps.
    mode_maps = {
        "team": [11, 8, 12, 13, 17, 3, 6, 9, 24, 27, 29, 30, 31, 37],
        "point": [1, 2, 10, 21, 22, 25, 28, 36],
        "flag": [5, 7, 16, 18, 26, 32, 33, 34],
        "treasure": [14, 19, 20, 23, 35],
        "elimination": [40, 41, 42, 1004, 1005],
        "bomb": [45],
    }
    fallback_names = {36: "爱琴广场", 37: "爱琴广场", 40: "曙光小镇", 41: "钟楼小镇", 42: "爱琴广场", 45: "湖畔小镇", 1004: "能源矿山高地", 1005: "能源矿山中心"}
    catalog = {"random": {"id": "random", "name": "随机地图", "preview": convert("ui/mapsandbg/previewmaps/skinc_smallmap_level_random.tga")}, "modes": {}}
    for mode, numbers in mode_maps.items():
        catalog["modes"][mode] = []
        for number in numbers:
            key = f"level{number}"
            preview = convert(f"ui/mapsandbg/previewmaps/skinc_smallmap_{key}.tga")
            if not preview:
                raise FileNotFoundError(key)
            catalog["modes"][mode].append({"id": key, "name": names.get(key, fallback_names.get(number, key)), "preview": preview})
    (OUT / "room_maps.json").write_text(json.dumps(catalog, ensure_ascii=False, indent=2), encoding="utf-8")


if __name__ == "__main__":
    main()
