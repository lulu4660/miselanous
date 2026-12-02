"""Slice SpriteCook sprite sheets into individual sprites.

Usage: python3 tools/slice_sheets.py   (run from forge-des-braises/)
Reads assets/raw/*.png, writes assets/sprites/*.png.
"""
from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / "assets" / "raw"
OUT = ROOT / "assets" / "sprites"
OUT.mkdir(parents=True, exist_ok=True)

# Display size (in logical game pixels, screen is 256 px wide) for each sprite.
# ("h", n) = fit height, ("box", n) = fit inside an n x n square.
TARGET = {
    "hero": ("h", 66), "anvil": ("h", 54),
    "m_slime": ("h", 24), "m_mushroom": ("h", 32), "m_wolf": ("h", 28), "m_goblin": ("h", 36),
    "m_kobold": ("h", 38), "m_bat": ("h", 32), "m_golem": ("h", 38), "m_skelminer": ("h", 40),
    "m_skeleton": ("h", 42), "m_ghost": ("h", 42), "m_witch": ("h", 40), "m_zombie": ("h", 42),
    "m_imp": ("h", 28), "m_magma": ("h", 42), "m_salamander": ("h", 24), "m_obsidian": ("h", 48),
    "b_treant": ("h", 88), "b_golemking": ("h", 92), "b_lich": ("h", 92), "b_dragon": ("h", 78),
}
ICON_BOX = 26


def downscale(im, name):
    """Area-average downscale that keeps a hard pixel-art silhouette."""
    mode, n = TARGET.get(name, ("box", ICON_BOX) if name.startswith("i_") else (None, 0))
    if mode is None:
        return im
    w, h = im.size
    k = n / h if mode == "h" else n / max(w, h)
    if k >= 1:
        return im
    nw, nh = max(1, round(w * k)), max(1, round(h * k))
    a = np.array(im).astype(np.float32) / 255.0
    pre = a.copy()
    pre[..., :3] *= pre[..., 3:4]
    pim = Image.fromarray((pre * 255).astype(np.uint8), "RGBA")
    small = np.array(pim.resize((nw, nh), Image.BOX)).astype(np.float32) / 255.0
    al = small[..., 3:4]
    rgb = np.where(al > 0.01, small[..., :3] / np.maximum(al, 1e-3), 0)
    # slight contrast boost to compensate for averaging
    rgb = np.clip((rgb - 0.5) * 1.08 + 0.5, 0, 1)
    out = np.concatenate([rgb, (al > 0.45).astype(np.float32)], -1)
    return Image.fromarray((out * 255).astype(np.uint8), "RGBA")


def dilate(mask, r):
    m = mask.copy()
    for _ in range(r):
        n = m.copy()
        n[1:, :] |= m[:-1, :]
        n[:-1, :] |= m[1:, :]
        n[:, 1:] |= m[:, :-1]
        n[:, :-1] |= m[:, 1:]
        m = n
    return m


def components(alpha, merge=3, min_area=40):
    mask = alpha > 8
    grown = dilate(mask, merge)
    h, w = mask.shape
    seen = np.zeros_like(mask, dtype=bool)
    boxes = []
    for y in range(h):
        for x in range(w):
            if grown[y, x] and not seen[y, x]:
                q = deque([(y, x)])
                seen[y, x] = True
                pts = []
                while q:
                    cy, cx = q.popleft()
                    pts.append((cy, cx))
                    for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        ny, nx = cy + dy, cx + dx
                        if 0 <= ny < h and 0 <= nx < w and grown[ny, nx] and not seen[ny, nx]:
                            seen[ny, nx] = True
                            q.append((ny, nx))
                ys = [p[0] for p in pts]
                xs = [p[1] for p in pts]
                y0, y1, x0, x1 = min(ys), max(ys) + 1, min(xs), max(xs) + 1
                sub = mask[y0:y1, x0:x1]
                if sub.sum() < min_area:
                    continue
                # tighten to real pixels
                yy, xx = np.nonzero(sub)
                boxes.append((x0 + xx.min(), y0 + yy.min(), x0 + xx.max() + 1, y0 + yy.max() + 1, int(sub.sum())))
    return boxes


def order_rows(boxes, rows):
    """Sort boxes into `rows` rows (by vertical centre), then left to right."""
    boxes = sorted(boxes, key=lambda b: (b[1] + b[3]) / 2)
    if rows == 1:
        return sorted(boxes, key=lambda b: b[0])
    # split by biggest vertical gaps between centres
    centres = [(b[1] + b[3]) / 2 for b in boxes]
    gaps = sorted(range(1, len(boxes)), key=lambda i: centres[i] - centres[i - 1], reverse=True)[: rows - 1]
    cuts = sorted(gaps)
    out, start = [], 0
    for c in cuts + [len(boxes)]:
        out += sorted(boxes[start:c], key=lambda b: b[0])
        start = c
    return out


def slice_sheet(sheet, names, rows, merge=3, min_area=40, flip=()):
    im = Image.open(RAW / f"{sheet}.png").convert("RGBA")
    a = np.array(im)
    boxes = components(a[:, :, 3], merge, min_area)
    # keep the N largest
    boxes = sorted(boxes, key=lambda b: b[4], reverse=True)[: len(names)]
    if len(boxes) != len(names):
        raise SystemExit(f"{sheet}: found {len(boxes)} parts, expected {len(names)}")
    boxes = order_rows(boxes, rows)
    for name, (x0, y0, x1, y1, _) in zip(names, boxes):
        part = im.crop((x0, y0, x1, y1))
        # clear stray pixels from neighbours inside the crop
        if name in flip:
            part = part.transpose(Image.FLIP_LEFT_RIGHT)
        part = downscale(part, name)
        part.save(OUT / f"{name}.png")
        print(f"{sheet}: {name} {part.size}")


def copy_single(src, name, flip=False, crop=True):
    im = Image.open(RAW / f"{src}.png").convert("RGBA")
    if crop:
        bbox = im.getbbox()
        if bbox:
            im = im.crop(bbox)
    if flip:
        im = im.transpose(Image.FLIP_LEFT_RIGHT)
    im = downscale(im, name)
    im.save(OUT / f"{name}.png")
    print(f"{src}: {name} {im.size}")


if __name__ == "__main__":
    # Monsters: everything ends up facing LEFT (toward the hero).
    slice_sheet("mobs1", ["m_slime", "m_mushroom", "m_wolf", "m_goblin"], 1)
    slice_sheet("mobs2", ["m_kobold", "m_bat", "m_golem", "m_skelminer"], 1, flip=("m_skelminer",))
    slice_sheet("mobs3", ["m_skeleton", "m_ghost", "m_witch", "m_zombie"], 1)
    slice_sheet("mobs4", ["m_imp", "m_magma", "m_salamander", "m_obsidian"], 1)
    for i, n in enumerate(["b_treant", "b_golemking", "b_lich", "b_dragon"], 1):
        copy_single(f"boss{i}", n)
    copy_single("hero", "hero")
    copy_single("anvil", "anvil")
    # Items: 4 tiers per slot (cuir/fer/or/braise)
    slice_sheet("items1", [f"i_weapon{i}" for i in range(8)], 2, merge=1)
    slice_sheet("items2", [f"i_helm{i}" for i in range(4)] + [f"i_armor{i}" for i in range(4)], 2, merge=1)
    slice_sheet("items3", [f"i_gloves{i}" for i in range(4)] + [f"i_boots{i}" for i in range(4)], 2, merge=1)
    slice_sheet("items4", [f"i_amulet{i}" for i in range(4)] + [f"i_ring{i}" for i in range(4)]
                + [f"i_belt{i}" for i in range(4)], 3, merge=1)
    for i in range(1, 5):
        copy_single(f"bg{i}", f"bg{i}", crop=False)
