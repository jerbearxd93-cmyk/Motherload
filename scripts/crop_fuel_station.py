# Crops the newer fuel station out of a frame of the newer gameplay video:
# the building on its concrete pad with the dark FUEL plate on its posts, the
# pump and its hose, with the dark green sky keyed out to transparency. The
# frame and the box are read from scripts/fuel-art.txt so the cut can be
# adjusted without touching this script.
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
SETTINGS = ROOT / "scripts/fuel-art.txt"
ART = ROOT / "Motherload/Art/fuel_station.png"
REVIEW = ROOT / "video-review/newer"
INSPECT = REVIEW / "fuel-art-inspect.png"
PREVIEW = REVIEW / "fuel-art-preview.png"


def read_settings():
    values = {}
    for line in SETTINGS.read_text().splitlines():
        line = line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, value = line.split("=", 1)
        values[key.strip()] = value.strip()
    return values


def is_sky(pixel):
    r, g, b = pixel[:3]
    return g > r + 14 and g > b + 14 and r < 60 and b < 60 and 15 < g < 150


def main():
    s = read_settings()
    frame = Image.open(ROOT / s["frame"]).convert("RGB")
    left, top, right, bottom = (int(s[k]) for k in ("left", "top", "right", "bottom"))
    pad_top = int(s["pad_top"])
    crop = frame.crop((left, top, right, bottom))
    width, height = crop.size
    print("frame", s["frame"], "crop", (left, top, right, bottom), "size", crop.size)

    # A zoomed look at the box with a grid every 20 frame pixels, to check it
    # sits around the station, its sign and its pad and nothing else.
    zoom = 3
    inspect = crop.resize((width * zoom, height * zoom), Image.NEAREST)
    draw = ImageDraw.Draw(inspect)
    for x in range(0, width, 20):
        colour = (255, 0, 255) if (left + x) % 100 else (255, 255, 0)
        draw.line([(x * zoom, 0), (x * zoom, height * zoom)], fill=colour, width=1)
    for y in range(0, height, 20):
        colour = (255, 0, 255) if (top + y) % 100 else (255, 255, 0)
        draw.line([(0, y * zoom), (width * zoom, y * zoom)], fill=colour, width=1)
    inspect.save(INSPECT)

    # Key the dark green sky above the pad out to transparency.
    rgba = crop.convert("RGBA")
    pixels = rgba.load()
    for y in range(height):
        if top + y >= pad_top:
            continue
        for x in range(width):
            if is_sky(pixels[x, y]):
                pixels[x, y] = (0, 0, 0, 0)

    # Trim to the station's own pixels.
    bbox = rgba.getchannel("A").getbbox()
    print("bbox in frame", (left + bbox[0], top + bbox[1], left + bbox[2], top + bbox[3]))
    trimmed = rgba.crop(bbox)
    print("art size", trimmed.size)
    trimmed.save(ART)

    # A zoomed look at the keyed art on a blue checker, to check the cut.
    checker = Image.new("RGBA", trimmed.size, (70, 100, 150, 255))
    checker_pixels = checker.load()
    for y in range(trimmed.height):
        for x in range(trimmed.width):
            if ((x // 8) + (y // 8)) % 2 == 0:
                checker_pixels[x, y] = (90, 120, 170, 255)
    preview = Image.alpha_composite(checker, trimmed)
    preview = preview.resize((trimmed.width * zoom, trimmed.height * zoom), Image.NEAREST)
    preview.convert("RGB").save(PREVIEW)


if __name__ == "__main__":
    main()
