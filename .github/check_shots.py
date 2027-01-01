"""Checks the colours in the upper part of two screenshots of one display, and that they differ."""
import sys
from PIL import Image, ImageChops

display, top = sys.argv[1:3]
a, b = (Image.open(f"shots/{display}-{top}-{x}.png").convert("RGB") for x in "ab")
area = (0, 150, a.width, int(a.height * 0.45))
a, b = a.crop(area), b.crop(area)


def pixels(image):
    raw = image.resize((200, 200)).tobytes()
    return [raw[i:i + 3] for i in range(0, len(raw), 3)]


def share(image, test):
    return sum(map(test, pixels(image))) / 40000


blue = share(a, lambda p: p[2] > p[0] + 25)
skin = share(a, lambda p: p[0] > p[2] + 40)
changed = share(ImageChops.difference(a, b), lambda p: max(p) > 20)
grid = [a.resize((5, 5)).getpixel((x, y)) for y in range(5) for x in range(5)]
print(f"CHECK display {display}, top {top}: blue {blue:.3f}, skin {skin:.3f}, changed {changed:.4f}")
print("CHECK grid", " ".join("%02x%02x%02x" % p for p in grid))
background = share(a, lambda p: max(p) > 190 and max(p) - min(p) < 14)
if top == "0":
    minimum = {"0": (0.08, 0.04), "1": (0.10, 0.0), "2": (0.002, 0.0), "3": (0.08, 0.04)}[display]
else:
    minimum = (0.0, 0.01)  # other colours: some skin, and a body in front of the background
    if not 0.15 < background < 0.75:
        sys.exit(1)
sys.exit(0 if blue >= minimum[0] and skin >= minimum[1] and changed > 0.0005 else 1)
