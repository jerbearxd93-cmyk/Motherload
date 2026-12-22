# Cuts the newer surface pictures out of frames of the newer gameplay
# video: the buildings on their pads with the dark green sky keyed out, and
# the ground tiles (the soil with its grass edge and the concrete pad).
# Each [name] section gives:
#   frame      the frame to cut from (its 1280x720 pixels)
#   left/top/right/bottom   the box to cut in the frame
#   key_top    sky above this frame y is keyed out; 0 leaves the cut as is
#   key        yes to key the sky, no to keep the pixels as they are
#   trim       yes to trim to the cut's own pixels, no to keep the box size
#   protect    frame boxes kept from keying, as x0:y0:x1:y1 separated by commas
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
SETTINGS = ROOT / "scripts/surface-art.txt"
ART_DIR = ROOT / "Motherload/Art"
REVIEW = ROOT / "video-review/newer"


def read_sections():
    sections = {}
    current = None
    for raw in SETTINGS.read_text().splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        if line.startswith("[") and line.endswith("]"):
            current = {}
            sections[line[1:-1].strip()] = current
            continue
        if current is None or "=" not in line:
            continue
        key, value = line.split("=", 1)
        current[key.strip()] = value.strip()
    return sections


def is_sky(pixel):
    r, g, b = pixel[:3]
    return g > r + 14 and g > b + 14 and r < 60 and b < 60 and 15 < g < 150


def box_of(text, default=None):
    if not text:
        return default
    numbers = [int(part.strip()) for part in text.split(",")]
    return (numbers[0], numbers[1], numbers[2], numbers[3])


def colour_of(hex_text):
    text = hex_text.strip().lstrip("#")
    return (int(text[0:2], 16), int(text[2:4], 16), int(text[4:6], 16), 255)


def main():
    sections = read_sections()
    for name, s in sections.items():
        frame = Image.open(ROOT / s["frame"]).convert("RGB")
        left, top, right, bottom = (int(s[k]) for k in ("left", "top", "right", "bottom"))
        key_top = int(s.get("key_top", "0"))
        key = s.get("key", "yes") != "no"
        trim = s.get("trim", "yes") != "no"
        protects = []
        for part in s.get("protect", "").split(","):
            box = box_of(part, None)
            if box:
                protects.append(box)
        # A mirrored copy of one side of a building fills pixels the pod or
        # another prop covers: axis,x0,x1,y0,y1 in the frame's own pixels.
        mirror_text = s.get("mirror", "")
        if mirror_text:
            axis, x0, x1, y0, y1 = (int(v) for v in mirror_text.split(","))
            source = frame.copy()
            pixels = frame.load()
            source_pixels = source.load()
            for y in range(y0, y1 + 1):
                for x in range(x0, x1 + 1):
                    dst_x = 2 * axis - x
                    if 0 <= dst_x < frame.width:
                        pixels[dst_x, y] = source_pixels[x, y]
        crop = frame.crop((left, top, right, bottom))
        width, height = crop.size
        print(name, s["frame"], "crop", (left, top, right, bottom), "size", crop.size)

        # A short column report for the save probe helps place the erasing
        # around its antenna: bright pixels are the moon, grey ones the rig.
        if name == "save_probe":
            probe_pixels = crop.convert("RGB").load()
            for fy in range(top, top + height, 3):
                bright = []
                grey = []
                for x in range(width):
                    r, g, b = probe_pixels[x, fy - top]
                    if min(r, g, b) > 130:
                        bright.append(left + x)
                    elif abs(r - g) < 22 and abs(g - b) < 22 and 70 < g < 215:
                        grey.append(left + x)
                if bright:
                    print("bright", fy, min(bright), max(bright))
                if grey:
                    print("grey", fy, min(grey), max(grey))


        # A zoomed look with a grid every 20 frame pixels, to check the box
        # sits around the picture and nothing else.
        zoom = 3
        inspect = crop.resize((width * zoom, height * zoom), Image.NEAREST)
        draw = ImageDraw.Draw(inspect)
        for x in range(0, width, 20):
            colour = (255, 0, 255) if (left + x) % 100 else (255, 255, 0)
            draw.line([(x * zoom, 0), (x * zoom, height * zoom)], fill=colour, width=1)
        for y in range(0, height, 20):
            colour = (255, 0, 255) if (top + y) % 100 else (255, 255, 0)
            draw.line([(0, y * zoom), (width * zoom, y * zoom)], fill=colour, width=1)
        inspect.save(REVIEW / f"{name}-inspect.png")

        rgba = crop.convert("RGBA")
        pixels = rgba.load()

        # Pixels a prop covered are painted over: first the mirror already
        # copied into the frame, then plain boxes and ellipses in frame
        # coordinates, as x0:y0:x1:y1:#RRGGBB.
        for item in s.get("erase", "").split(";"):
            item = item.strip()
            if not item:
                continue
            numbers = [int(v) for v in item.split(":")]
            if len(numbers) == 4:
                x0, y0, x1, y1 = numbers
                for y in range(max(0, y0 - top), min(height, y1 - top)):
                    for x in range(max(0, x0 - left), min(width, x1 - left)):
                        pixels[x, y] = (0, 0, 0, 0)
        for key_name, shape in (("paint", "box"), ("ellipse", "ellipse")):
            for item in s.get(key_name, "").split(";"):
                item = item.strip()
                if ":" not in item:
                    continue
                coords, hex_text = item.rsplit(":", 1)
                numbers = [int(v) for v in coords.split(":")]
                if len(numbers) != 4:
                    continue
                x0, y0, x1, y1 = numbers
                colour = colour_of(hex_text)
                for y in range(max(0, y0 - top), min(height, y1 - top)):
                    for x in range(max(0, x0 - left), min(width, x1 - left)):
                        if shape == "ellipse":
                            cx = (x0 + x1) / 2
                            cy = (y0 + y1) / 2
                            rx = max(1, (x1 - x0) / 2)
                            ry = max(1, (y1 - y0) / 2)
                            fx, fy = left + x, top + y
                            if ((fx - cx) / rx) ** 2 + ((fy - cy) / ry) ** 2 > 1:
                                continue
                        pixels[x, y] = colour

        if key:
            pixels = rgba.load()
            for y in range(height):
                if top + y >= key_top:
                    continue
                for x in range(width):
                    fx, fy = left + x, top + y
                    if any(b[0] <= fx < b[2] and b[1] <= fy < b[3] for b in protects):
                        continue
                    if is_sky(pixels[x, y]):
                        pixels[x, y] = (0, 0, 0, 0)

        if trim:
            bbox = rgba.getchannel("A").getbbox()
            if bbox:
                print(name, "bbox in frame",
                      (left + bbox[0], top + bbox[1], left + bbox[2], top + bbox[3]))
                rgba = rgba.crop(bbox)
        # A cut from a recording at another zoom is brought to the same tile
        # size as the others, so the art stands at the same scale in the world.
        scale_text = s.get("scale", "")
        if scale_text:
            factor = float(scale_text)
            rgba = rgba.resize((max(1, int(rgba.width * factor + 0.5)),
                                max(1, int(rgba.height * factor + 0.5))), Image.LANCZOS)
        print(name, "art size", rgba.size)
        if not name.startswith("probe"):
            rgba.save(ART_DIR / f"{name}.png")

        # A zoomed look at the cut on a blue checker, to check the keying.
        checker = Image.new("RGBA", rgba.size, (70, 100, 150, 255))
        checker_pixels = checker.load()
        for y in range(rgba.height):
            for x in range(rgba.width):
                if ((x // 8) + (y // 8)) % 2 == 0:
                    checker_pixels[x, y] = (90, 120, 170, 255)
        preview = Image.alpha_composite(checker, rgba)
        preview = preview.resize((rgba.width * zoom, rgba.height * zoom), Image.NEAREST)
        preview.convert("RGB").save(REVIEW / f"{name}-preview.png")


if __name__ == "__main__":
    main()
