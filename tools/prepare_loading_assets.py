"""Convert the original Chinese match loading screen and 12-frame runner."""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SOURCE = Path("C:/Game/Remake-Game/game-source")
OUT = ROOT / "assets/battle/loading"


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    sources = {
        "team": SOURCE / "AvatarStar_zh_cn_cache/ui/mapsandbg/loading/skind_loadingmap_04.dds",
        "runner": SOURCE / "AvatarStar_cache/vfx/textures/vfx_dongzuo.dds",
        "loading": SOURCE / "AvatarStar_cache/ui/skinf/skin_loading.tga",
        "loading_fill": SOURCE / "AvatarStar_cache/ui/skinf/skin_loadingbg.tga",
    }
    for name, path in sources.items():
        Image.open(path).convert("RGBA").save(OUT / (name + ".png"))
    print("Prepared original team loading artwork, loading indicator and 12 runner frames")


if __name__ == "__main__":
    main()
