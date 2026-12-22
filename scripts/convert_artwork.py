#!/usr/bin/env python3
"""Convert the two uploaded artwork photos into the app's pictures.

artwork/source/icon_source.png (2048x2048) becomes the app icon at
.freemilk/icon.png (1024x1024 PNG), which the build turns into the AppIcon
set and the feed icon. artwork/source/home_screen_source.png (1344x2918)
becomes Motherload/Art/home_art.png (760x1650 PNG), which the home screen
draws when it is in the bundle.
"""
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "artwork" / "source"


def save(source, target, size, description):
    image = Image.open(SOURCE / source).convert("RGBA")
    image = image.resize(size, Image.LANCZOS)
    target.parent.mkdir(parents=True, exist_ok=True)
    image.save(target, format="PNG", optimize=True)
    print("{0} -> {1} {2}x{3} ({4})".format(
        source, target.relative_to(ROOT), size[0], size[1], description))


def main():
    save("icon_source.png", ROOT / ".freemilk" / "icon.png", (1024, 1024),
         "app icon")
    save("home_screen_source.png",
         ROOT / "Motherload" / "Art" / "home_art.png", (760, 1650),
         "home screen art")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
