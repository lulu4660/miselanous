"""Share of each expected colour in the upper part of the screenshots of one display."""
import sys
from PIL import Image, ImageChops

display = sys.argv[1]
a, b = (Image.open(f"shots/{display}-{x}.png").convert("RGB") for x in "ab")
area = (0, 150, a.width, int(a.height * 0.45))
a, b = a.crop(area), b.crop(area)
pixels = list(a.resize((200, 200)).getdata())
share = lambda test: sum(map(test, pixels)) / len(pixels)
blue = share(lambda p: p[2] > p[0] + 25)
skin = share(lambda p: p[0] > p[2] + 40)
changed = sum(1 for p in ImageChops.difference(a, b).resize((200, 200)).getdata() if max(p) > 20) / 40000
print(f"CHECK display {display}: size {a.size}, blue {blue:.3f}, skin {skin:.3f}, changed {changed:.3f}")
minimum = {"0": (0.08, 0.04), "1": (0.10, 0.0), "2": (0.002, 0.0)}[display]
assert blue >= minimum[0] and skin >= minimum[1] and changed > 0.001, "the picture is not what was expected"
