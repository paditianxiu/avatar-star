"""Export original item icons and explicitly configured offline chest rewards.

The cache has no server item/drop tables. Names with no text-to-resource link
use a descriptive family name and resource number, never an invented rare name.
"""
from pathlib import Path
import json
import re
import shutil
from PIL import Image
from prepare_lobby_assets import CACHE, ZH, ROOT, convert

NAMES = {
    "wim_steel": "合金钢", "wim_alloy": "合金", "wim_composite": "复合材料",
    "wim_detonator": "高能炸药", "wim_abrasive": "研磨剂",
    "bengdai": "绷带", "bandage_02": "优质绷带", "handage_02": "优质绷带",
    "leechdom_blood_serum": "抗毒血清", "leechdom_cardiac": "强心剂",
    "leechdom_first_aid_kit": "急救包", "leechdom_first_aid_kit_pet": "宠物急救包",
    "food_cookies": "开心饼干", "food_ham": "火腿", "food_lobster": "龙虾大餐",
    "gift_mooncake": "月饼", "gift_sweet": "糖果", "gift_zongzi": "粽子",
    "instrument_life": "生命探测器", "ticket_anabiosis": "复活券",
    "ticket_anabiosis_all": "全队复活券", "ticket_complementarity": "补给券",
    "intensify_lock": "强化保护券", "intensify_luck": "强化增幅剂",
    "intensify_notch": "开槽工具", "intensify_release": "强化解除工具",
    "intensify_translation": "强化转移工具", "intensify_unchain": "解锁工具",
    "sociality_rename": "改名卡", "avatar_design01": "造型设计券",
    "gem_01": "原石", "exp150": "50%经验加成卡", "exp200": "100%经验加成卡",
    "gb10": "10%金币加成卡", "gb20": "20%金币加成卡", "gb50": "50%金币加成卡",
    "vip01": "VIP贵宾卡", "maskant": "保护剂", "medal_glory": "荣誉勋章",
    "herocard": "英雄卡", "humancard": "角色卡", "pet_skill01": "宠物技能书",
}
GESTURES = dict(zip(
    ["ancient", "beck", "charge", "congratulate", "defiance", "disdain", "help", "mj", "nobody", "pity", "ride", "russia", "salute", "street1"],
    ["复古舞", "招手", "冲锋", "祝贺", "挑衅", "蔑视", "呼救", "迈克的经典舞步", "nobody", "无奈", "骑马舞", "民族舞1", "敬礼", "街舞1"]))
CHESTS = dict(zip(
    ["jin", "yin", "tong", "mu", "tie", "jun", "huwei", "tuji", "zhongzhuang", "shenghuazhuanjia"],
    ["黄金宝箱", "白银宝箱", "青铜宝箱", "木宝箱", "铁宝箱", "军用宝箱", "护卫兵宝箱", "突击兵宝箱", "重装兵宝箱", "生化专家宝箱"]))
FAMILIES = {"piece_": "碎片", "blueprint": "合成图纸", "book_boss_": "首领图鉴", "book_worldview": "世界图鉴",
            "pet_food": "宠物口粮", "libao": "礼包", "gem2_": "特殊宝石", "card_month_": "月卡",
            "loudspeaker": "大喇叭", "badge": "公会徽章", "ring": "指环", "wing": "翅膀",
            "bird": "飞鸟宠物", "dog": "小狗宠物", "dragon": "飞龙宠物", "human": "人形宠物",
            "monster": "怪兽宠物", "fish": "小鱼宠物"}


def main():
    output = ROOT / "assets/lobby/items"
    output.mkdir(parents=True, exist_ok=True)
    translations = {k.lower(): v for k, v in re.findall(r'id_datalist_(\w+)\s*=\s*"([^"\n]+)"', (ZH / "scripts/game_text.lua").read_text(encoding="utf-8"))}
    weapons = json.loads((ROOT / "assets/lobby/weapon_inventory.json").read_text(encoding="utf-8"))
    weapon_names = {w["id"]: w["name"] for w in weapons}
    items = []
    for source in sorted((CACHE / "ui/skinf/lobby").glob("*.tga")):
        key = source.stem.lower()
        if "disabled" in key:
            continue
        category, kind, name = 1, "item", NAMES.get(key, "")
        if key.startswith("baoxiang_"):
            kind, name = "chest", CHESTS[key[9:]]
        elif key.startswith("yaoshi_"):
            kind = "key"
            suffix = key[7:].replace("jun_", "")
            name = {"jin": "金钥匙", "yin": "银钥匙", "tong": "铜钥匙"}.get(suffix, CHESTS.get(suffix, "军用宝箱").replace("宝箱", "钥匙"))
        elif key.startswith("gesture_"):
            category, kind, name = 2, "gesture", GESTURES[key[8:]]
        elif key.startswith("gem_") and not name:
            match = re.fullmatch(r"gem_(red|yellow|green|blue)(\d+)(?:_(\d+))?", key)
            if match:
                name = {"02": "纯净的", "03": "光泽的", "04": "璀璨的", "05": "罕见的"}.get(match[2], "") + {"red": "红宝石", "yellow": "黄宝石", "green": "绿宝石", "blue": "蓝宝石"}[match[1]]
                if match[3]:
                    name += " · " + match[3]
        elif not name:
            for prefix, title in FAMILIES.items():
                if key.startswith(prefix):
                    if key.startswith("piece_") and key[6:] in weapon_names:
                        name = "碎片：" + weapon_names[key[6:]]
                    else:
                        name = title + " · " + key[len(prefix):].strip("_").replace("_indie", "")
                    break
        if not name:
            continue  # Skills, weapon icons, buffs and mode badges are not items.
        if key == "avatar_design01":
            category = 3
        name = translations.get(key, name)
        target = output / (key + ".png")
        Image.open(source).convert("RGBA").save(target)
        items.append({"id": key, "name": name, "kind": kind, "category": category,
                      "icon": "res://assets/lobby/items/" + target.name, "initial_quantity": 999 if category == 1 else 1})
    priority = {"wim_steel": 0, "wim_abrasive": 1, "baoxiang_jin": 2, "yaoshi_jin": 3,
                "baoxiang_yin": 4, "yaoshi_yin": 5, "baoxiang_tong": 6, "yaoshi_tong": 7}
    items.sort(key=lambda row: (priority.get(row["id"], 8 if row["kind"] == "chest" else 9), row["id"]))
    for order, item in enumerate(items):
        item["sort_order"] = order
    (ROOT / "assets/lobby/item_inventory.json").write_text(json.dumps(items, ensure_ascii=False, indent=2), encoding="utf-8")
    configs = {}
    for suffix, name in CHESTS.items():
        resource = "baoxiang_" + suffix
        key = "yaoshi_" + ("jun_" + suffix if suffix in ["huwei", "tuji", "zhongzhuang", "shenghuazhuanjia"] else suffix)
        for state in ["close", "open", "02"]:
            convert(f"ui/skinf/skin_{resource}_{state}.tga")
        # Only gold/silver/copper have the original machine's key thumbnails.
        small_key = convert(f"ui/skinf/skin_baoxiang_{key}_02.tga")
        pool = [{"id": w["id"], "kind": "weapon", "quantity": 1, "weight": 1} for w in weapons]
        if suffix != "jin":
            pool += [{"id": k, "kind": "item", "quantity": 5, "weight": 40} for k in ["wim_steel", "wim_alloy", "wim_composite", "wim_detonator", "wim_abrasive"]]
        configs[resource] = {"name": name, "key_id": key, "resource": resource, "key_icon": small_key or f"res://assets/lobby/items/{key}.png",
                             "key_price": {"jin": 100, "yin": 50, "tong": 10}.get(suffix, 50), "pool": pool,
                             "milestones": [{"threshold": t, "rewards": [{"id": key, "kind": "item", "quantity": q}]} for t, q in [(10, 2), (30, 5), (60, 10), (100, 15), (150, 30)]]}
    (ROOT / "assets/lobby/chests.json").write_text(json.dumps(configs, ensure_ascii=False, indent=2), encoding="utf-8")
    shutil.copy2(CACHE / "audio/wav/ui/convert_item.wav", ROOT / "assets/audio/ui/chest_open.wav")
    print(f"Prepared {len(items)} items and {len(configs)} local chest configurations")


if __name__ == "__main__":
    main()
