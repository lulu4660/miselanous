"""Builds the dressed adult body of the demo from the MakeHuman base mesh and its shape targets (all CC0).

Usage: python3 tools/body.py <mpfb2 checkout> app/src/main/resources/body.bin      (needs numpy and scipy)
mpfb2 is https://github.com/makehumancommunity/mpfb2. Metres; x = body's left, y = up, z = forward.

Three surfaces are written: a close-fitting top and trousers (made from MakeHuman's "tights" helper), which the
app cuts and drapes into all its clothes, and the skin that some of these clothes leave free: arms, neck, back and
waist. The chest and everything below the waist exist as clothes only.
"""
import gzip
import json
import os
import struct
import sys

import numpy as np
from scipy import sparse
from scipy.spatial import cKDTree

DATA = os.path.join(sys.argv[1], "src/mpfb/data")
ORIGIN = np.array([0.0, 0.352, 0.055])  # puts the tip of the chest where NatuPy has it

SHAPE = {  # an adult woman with a narrow waist and wide hips
    "macrodetails/caucasian-female-young": 1.0,  # "young" is 25 years in MakeHuman
    "macrodetails/universal-female-young-averagemuscle-averageweight": 1.0,
    "macrodetails/proportions/female-young-averagemuscle-averageweight-idealproportions": 1.0,
    "torso/measure-waist-circ-decr": 0.45,
    "torso/measure-hips-circ-incr": 0.35,
    "buttocks/buttocks-volume-incr": 0.30,
    "stomach/stomach-tone-incr": 0.50,
    "neck/measure-neck-circ-decr": 0.25,
}
CUP = "breast/female-young-averagemuscle-averageweight-"
SMALL = {CUP + "mincup-averagefirmness": 1.0}
LARGE = {CUP + "maxcup-averagefirmness": 0.35, CUP + "maxcup-maxfirmness": 0.65}

SKIN, TOP, TROUSERS = 0, 1, 2
BONES = ["spine_03", "upperarm_l", "lowerarm_l", "hand_l", "upperarm_r", "lowerarm_r", "hand_r",
         "thigh_l", "calf_l", "thigh_r", "calf_r"]


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def read_mesh():
    vertices, faces, group = [], {}, None
    for line in open(os.path.join(DATA, "3dobjs/base.obj")):
        p = line.split()
        if not p:
            continue
        if p[0] == "v":
            vertices.append([float(x) for x in p[1:4]])
        elif p[0] == "g":
            group = p[1]
        elif p[0] == "f":
            f = [int(x.split("/")[0]) - 1 for x in p[1:]]
            faces.setdefault(group, []).append(f if len(f) == 4 else f + f[:1])
    return np.array(vertices), {k: np.array(v) for k, v in faces.items()}


def targets(weights, n):
    out = np.zeros((n, 3))
    for name, weight in weights.items():
        for line in gzip.open(os.path.join(DATA, "targets", name + ".target.gz"), "rt"):
            if line.strip() and line[0] != "#":
                p = line.split()
                out[int(p[0])] += weight * np.array([float(x) for x in p[1:4]])
    return out


def subdivide(quads, n):
    """One Catmull-Clark step: the matrix from old to new vertices, and the new quads."""
    edges = np.sort(np.stack([quads, np.roll(quads, -1, 1)], 2).reshape(-1, 2), 1)
    unique, where, uses = np.unique(edges, axis=0, return_inverse=True, return_counts=True)
    m, e = len(quads), len(unique)
    where = where.reshape(m, 4)
    face = sparse.csr_matrix((np.full(4 * m, .25), (np.repeat(np.arange(m), 4), quads.ravel())), (m, n))
    middle = sparse.csr_matrix((np.full(2 * e, .5), (np.repeat(np.arange(e), 2), unique.ravel())), (e, n))
    touch = sparse.csr_matrix((np.ones(4 * m), (where.ravel(), np.repeat(np.arange(m), 4))), (e, m))
    border = uses < 2
    inner = sparse.diags((~border).astype(float))
    edge = sparse.diags(border.astype(float)) @ middle + inner @ (0.5 * middle + 0.25 * (touch @ face))
    vf = sparse.csr_matrix((np.ones(4 * m), (quads.ravel(), np.repeat(np.arange(m), 4))), (n, m))
    ve = sparse.csr_matrix((np.ones(2 * e), (unique.ravel(), np.repeat(np.arange(e), 2))), (n, e))
    k = np.maximum(np.asarray(vf.sum(1)).ravel(), 1)
    on_border = np.asarray(ve @ border.astype(float)).ravel() > 0
    smooth = (sparse.diags(1 / k) @ (vf @ face) + 2 * sparse.diags(1 / np.maximum(np.asarray(ve.sum(1)).ravel(), 1))
              @ (ve @ middle) + sparse.diags(k - 3.0))
    smooth = sparse.diags(1 / k) @ smooth
    rim = 0.75 * sparse.identity(n) + 0.125 * (ve @ sparse.diags(border * 1.0) @ (2 * middle)
                                                - 2 * sparse.identity(n))
    old = sparse.diags((~on_border).astype(float)) @ smooth + sparse.diags(on_border.astype(float)) @ rim
    f = np.arange(m) + n + e
    w = where + n
    new = np.stack([np.stack([quads[:, i], w[:, i], f, w[:, i - 1]], 1) for i in range(4)], 1).reshape(-1, 4)
    return sparse.vstack([old, edge, face]).tocsr(), new


def normals(v, quads):
    d = np.cross(v[quads[:, 2]] - v[quads[:, 0]], v[quads[:, 3]] - v[quads[:, 1]])
    d /= np.maximum(np.linalg.norm(d, axis=1), 1e-12)[:, None]
    out = np.zeros_like(v)
    for i in range(4):
        np.add.at(out, quads[:, i], d)
    return out / np.maximum(np.linalg.norm(out, axis=1), 1e-12)[:, None]


def rotation(axis, degrees):
    x, y, z = np.array(axis) / np.linalg.norm(axis)
    c, s = np.cos(np.radians(degrees)), np.sin(np.radians(degrees))
    k = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]])
    return np.eye(3) + s * k + (1 - c) * (k @ k)


class Skeleton:
    def __init__(self, v, faces):
        rig = json.load(open(os.path.join(DATA, "rigs/standard/rig.game_engine.json")))
        weights = json.load(open(os.path.join(DATA, "rigs/standard/weights.game_engine.json")))["weights"]
        cubes = {k: np.unique(f) for k, f in faces.items() if k.startswith("joint-")}
        self.names = [b for b in rig if b != "Root"]
        self.head = {b: v[cubes[rig[b]["head"]["cube_name"]]].mean(0) for b in self.names}
        self.parent = {b: rig[b]["parent"] for b in self.names}
        self.weights = np.zeros((len(v), len(self.names)))
        for j, b in enumerate(self.names):
            for i, w in weights[b]:
                self.weights[i, j] = w
        self.weights /= np.maximum(self.weights.sum(1), 1e-9)[:, None]

    def pose(self, turns):
        """Rotation and shift of every bone for rotations given in the frame of the body."""
        done = {}

        def solve(b):
            if b not in done:
                up = self.parent[b]
                r, t = solve(up) if up in self.head else (np.eye(3), np.zeros(3))
                own = turns.get(b, np.eye(3))
                done[b] = (r @ own, t + r @ (self.head[b] - own @ self.head[b]))
            return done[b]
        return {b: solve(b) for b in self.names}

    def move(self, v, pose):
        out = np.zeros_like(v)
        for j, b in enumerate(self.names):
            r, t = pose[b]
            out += self.weights[:, j:j + 1] * (v @ r.T + t)
        return out


def turn_to(a, b):
    """Shortest rotation that takes direction a to direction b."""
    a, b = a / np.linalg.norm(a), np.array(b) / np.linalg.norm(b)
    axis = np.cross(a, b)
    if np.linalg.norm(axis) < 1e-6:
        return np.eye(3)
    return rotation(axis, np.degrees(np.arctan2(np.linalg.norm(axis), a @ b)))


def relaxed(bones):
    """Arms hanging, slightly bent, thumbs to the front and fingers half closed."""
    turns, h = {}, bones.head
    for side, s in (("l", 1), ("r", -1)):
        up, low, hand = (x + "_" + side for x in ("upperarm", "lowerarm", "hand"))
        aims = [(up, h[low] - h[up], (0.17 * s, -1, -0.06)), (low, h[hand] - h[low], (0.07 * s, -1, 0.20)),
                (hand, h["middle_01_" + side] - h[hand], (-0.02 * s, -1, 0.14))]
        world = {}
        for name, rest, aim in aims:
            r = turn_to(rest, aim)
            # Roll around the limb until the thumb side points forward, little by little down the arm.
            aim = np.array(aim) / np.linalg.norm(aim)
            thumb = r @ (h["index_01_" + side] - h["pinky_01_" + side])
            want = np.array([-0.25 * s, 0, 1.0])
            thumb, want = (x - aim * (x @ aim) for x in (thumb, want))
            roll = np.degrees(np.arctan2(np.cross(thumb, want) @ aim, thumb @ want))
            world[name] = rotation(aim, roll * {up: 0.15, low: 0.6, hand: 1.0}[name]) @ r
        turns[up] = world[up]
        turns[low] = world[up].T @ world[low]
        turns[hand] = world[low].T @ world[hand]
        across = h["pinky_01_" + side] - h["index_01_" + side]
        finger = h["middle_03_" + side] - h["middle_01_" + side]
        palm = h["thumb_03_" + side] - h["index_01_" + side]
        sign = np.sign(np.cross(across, finger) @ palm)
        for k, name in enumerate(("index", "middle", "ring", "pinky")):
            for joint in (1, 2, 3):
                turns[f"{name}_0{joint}_{side}"] = rotation(across, sign * (24 + 4 * k))
    return turns


def occlusion(v, n, quads, directions=160):
    """Share of the sky that each vertex does not see, from depth pictures of the body."""
    rng = np.random.default_rng(1)
    a, b = rng.random((2, 9, len(quads), 1))
    dots = ((1 - a) * ((1 - b) * v[quads[:, 0]] + b * v[quads[:, 1]])
            + a * ((1 - b) * v[quads[:, 3]] + b * v[quads[:, 2]])).reshape(-1, 3)
    seen, total = np.zeros(len(v)), np.zeros(len(v))
    for i in range(directions):
        y = 1 - 2 * (i + .5) / directions
        phi = i * np.pi * (3 - 5**.5)
        d = np.array([np.cos(phi) * (1 - y * y)**.5, y, np.sin(phi) * (1 - y * y)**.5])
        u = np.cross(d, [0, 1, 0] if abs(y) < .9 else [1, 0, 0])
        u /= np.linalg.norm(u)
        w = np.cross(d, u)
        cell = 0.006

        def at(p):
            return (np.round(p @ u / cell).astype(int) + 200) * 400 + np.round(p @ w / cell).astype(int) + 200
        depth = np.full(160000, -9.0)
        np.maximum.at(depth, at(dots), dots @ d)
        facing = np.maximum(n @ d, 0) * (1.0 if y > -0.2 else 0.5)
        q = v + 0.004 * n
        seen += facing * (depth[at(q)] < q @ d + 0.010)
        total += facing
    return 1 - seen / np.maximum(total, 1e-9)


def armhole(p):
    """Distance to the armhole of a sleeveless top, positive on the side of the trunk. p is before posing."""
    side = np.interp(p[:, 1], [0.20, 0.385, 0.42, 0.47, 0.52, 0.60], [0.22, 0.166, 0.139, 0.120, 0.114, 0.116])
    return 0.85 * (side - np.abs(p[:, 0]))


def along_arm(p, bones, weight):
    """Length along the arm from the shoulder joint; negative on the trunk."""
    shoulder, elbow, wrist = (bones.head[b] for b in ("upperarm_l", "lowerarm_l", "hand_l"))
    q = np.abs(p * [1, 0, 0]) + p * [0, 1, 1]
    upper, lower = np.linalg.norm(elbow - shoulder), np.linalg.norm(wrist - elbow)
    a = (q - shoulder) @ (elbow - shoulder) / upper
    b = (q - elbow) @ (wrist - elbow) / lower
    bend = smoothstep(-0.03, 0.03, a - upper)
    length = (1 - bend) * np.minimum(a, upper + 0.03) + bend * (upper + b)
    on = smoothstep(0.02, 0.35, weight)
    return on * length - (1 - on) * 0.06


def neighbours(quads, n):
    """Matrix that averages each vertex with those around it."""
    a = np.concatenate([quads, np.roll(quads, 1, 1)]).ravel()
    b = np.concatenate([np.roll(quads, 1, 1), quads]).ravel()
    m = sparse.csr_matrix((np.ones(len(a)), (a, b)), (n, n))
    m.data[:] = 1
    return sparse.diags(1 / np.maximum(np.asarray(m.sum(1)).ravel(), 1)) @ m


def fit_clothes(p, quads, skin, skin_normal):
    """Lays the cloth on the skin, except where it spans a hollow."""
    average = neighbours(quads, len(p))
    # Cloth spans the hollows: the navel, and everything between waist and thighs.
    belly = smoothstep(0.30, 0.24, p[:, 1]) * smoothstep(0.02, 0.06, p[:, 2])
    hips = smoothstep(0.20, 0.10, p[:, 1]) * smoothstep(-0.30, -0.12, p[:, 1])
    amount = np.maximum(belly, hips)[:, None] * 0.6
    q = p.copy()
    for _ in range(90):
        step = amount * (average @ q - q)
        q += step
        q -= 0.96 * amount * (average @ q - q)  # gives back the size that averaging takes away
    # Arms, neck, shoulders, back and waist touch the skin; the front of the chest keeps its own shape.
    place, near = cKDTree(skin).query(q)
    gap = ((q - skin[near]) * skin_normal[near]).sum(1)
    chest = smoothstep(0.50, 0.46, p[:, 1]) * smoothstep(0.27, 0.31, p[:, 1]) * smoothstep(-0.01, 0.05, p[:, 2])
    touch = (1 - chest) * smoothstep(0.10, 0.14, p[:, 1]) * (place < 0.03)
    shift = touch * (gap - 0.0012)
    shift = np.where(place < 0.03, np.minimum(shift, gap - 0.0012), shift)  # never below the skin
    return q - shift[:, None] * skin_normal[near]


def main(path):
    v, faces = read_mesh()
    n = len(v)
    bare = (v + targets(SHAPE, n)) * 0.1
    bones = Skeleton(bare, faces)
    pose = bones.pose(relaxed(bones))
    shapes = [bones.move(bare + 0.1 * d, pose) for d in
              (np.zeros((n, 3)), targets(SMALL, n), targets(LARGE, n))]
    heads = {b: pose[b][0] @ bones.head[b] + pose[b][1] - ORIGIN for b in BONES}
    group = np.array([next((BONES.index(x) for x in chain if x in BONES), 0) for chain in
                      ([b] + ancestors(b, bones.parent) for b in bones.names)])
    weights = np.zeros((n, len(BONES)))
    for j, g in enumerate(group):
        weights[:, g] += bones.weights[:, j]

    used, quads = np.unique(faces["body"], return_inverse=True)
    m, quads = subdivide(quads.reshape(-1, 4), len(used))
    skin = m @ bare[used]
    skin_normal = normals(skin, quads)

    def part(name, steps, surface):
        quads = faces[name]
        if name == "body":  # no head: the picture ends at the neck
            head = bones.weights[:, bones.names.index("head")]
            quads = quads[(head[quads] < 0.97).all(1) & (bare[quads][:, :, 1].max(1) < 0.66)]
        used, quads = np.unique(quads, return_inverse=True)
        quads = quads.reshape(-1, 4)
        matrix = sparse.identity(len(used)).tocsr()
        for _ in range(steps):
            m, quads = subdivide(quads, matrix.shape[0])
            matrix = m @ matrix
        rest = matrix @ bare[used]
        fine = matrix @ weights[used]
        moved = [matrix @ s[used] - ORIGIN for s in shapes]
        arm = fine[:, 1:7].sum(1)
        x, y, z = np.abs(rest[:, 0]), rest[:, 1], rest[:, 2]
        if name == "helper-tights":
            change = fit_clothes(rest, quads, skin, skin_normal) - rest
            moved = [s + change for s in moved]
            # Cloth of this thickness does not show what is under it on the chest.
            even = neighbours(quads, len(rest))
            front = smoothstep(0.24, 0.30, y) * smoothstep(0.47, 0.42, y) * smoothstep(0.03, 0.07, z) * (arm < 0.02)
            for _ in range(40):
                for k, s in enumerate(moved):
                    s = s + 0.60 * front[:, None] * (even @ s - s)
                    moved[k] = s - 0.61 * front[:, None] * (even @ s - s)
            keep = {TOP: y > -0.12, TROUSERS: (y > -0.30) & (y < 0.19) & (arm < 0.02)}[surface]
            keep = keep[quads].all(1)
        else:
            keep = (arm > 0.02) | (y > 0.425) | (z < -0.005) | ((x > 0.120) & (y > 0.370)) | (y < 0.290)
            keep &= (y > 0.115) | (arm > 0.5)
            keep = keep[quads].all(1)
        return dict(rest=rest, shapes=moved, weights=fine, quads=quads[keep], edge=armhole(rest),
                    arm=along_arm(rest, bones, arm), cloth=surface)

    parts = [part("helper-tights", 2, TOP), part("helper-tights", 2, TROUSERS), part("body", 1, SKIN)]

    # One list of vertices, unused ones dropped.
    offset, out = 0, {k: [] for k in ("rest", "edge", "arm", "cloth", "weights", "quads", "s0", "s1", "s2")}
    for p in parts:
        used, quads = np.unique(p["quads"], return_inverse=True)
        out["quads"].append(quads.reshape(-1, 4) + offset)
        offset += len(used)
        for k in ("rest", "edge", "arm", "weights"):
            out[k].append(p[k][used])
        out["cloth"].append(np.full(len(used), p["cloth"]))
        for i in range(3):
            out[f"s{i}"].append(p["shapes"][i][used])
    o = {k: np.concatenate(x) for k, x in out.items()}
    base, quads = o["s0"], o["quads"]
    shades = []
    for x in (base, o["s1"], o["s2"]):
        top = (o["cloth"][quads] == TOP).all(1)
        n = normals(x, quads)
        shades.append(np.where(o["cloth"] == TOP, occlusion(x, n, quads[top]), occlusion(x, n, quads)))
    # The arms move: what shades them now need not do so later.
    arms = o["weights"][:, 1:7].sum(1)
    shades = [np.minimum(x, 1 - 0.55 * arms) for x in shades]
    small, large = o["s1"] - base, o["s2"] - base
    # Volume that each step adds to one side, as a check against the sizes of NatuPy.
    cloth = (o["cloth"][quads] == TOP).all(1)
    for name, d, sign in (("small", small, -1), ("large", large, 1)):
        q = quads[cloth]
        area = 0.5 * np.cross(base[q[:, 2]] - base[q[:, 0]], base[q[:, 3]] - base[q[:, 1]])
        both = (area * d[q].mean(1)).sum()
        print(f"{name}: about {5e5 * both:.0f} mL per side")

    # First what changes with the chest, then the vertices next to it, whose normals change too, then the rest
    # of the top on the trunk, which a loose garment moves as well.
    moves = np.abs(small).max(1) + np.abs(large).max(1) > 1e-5
    beside = np.zeros(len(base), bool)
    beside[quads[moves[quads].any(1)]] = True
    trunk = (o["cloth"] == TOP) & (o["weights"][:, 1:7].sum(1) < 0.5)
    order = np.argsort(np.where(moves, 0, np.where(beside, 1, np.where(trunk, 2, 3))), kind="stable")
    back = np.empty(len(order), int)
    back[order] = np.arange(len(order))
    chest, changing, loose = (int(x.sum()) for x in (moves, moves | beside, moves | beside | trunk))
    quads = back[quads]
    w = o["weights"][order]
    top4 = np.argsort(-w, axis=1)[:, :4]
    strong = np.take_along_axis(w, top4, 1)
    strong = np.round(strong / strong.sum(1)[:, None] * 255).astype(int)
    strong[:, 0] += 255 - strong.sum(1)
    tri = np.concatenate([quads[:, [0, 1, 2]], quads[:, [0, 2, 3]]])
    tri = tri[(tri[:, 0] != tri[:, 1]) & (tri[:, 1] != tri[:, 2]) & (tri[:, 0] != tri[:, 2])]

    def short(a, unit):
        return np.round(np.clip(a / unit, -32767, 32767)).astype("<i2").tobytes()
    with open(path, "wb") as f:
        f.write(struct.pack("<6I", len(order), len(tri), chest, changing, loose, len(BONES)))
        f.write(np.array([heads[b] for b in BONES], "<f4").tobytes())
        f.write(short(base[order], 5e-5))
        f.write(short(small[order][:chest], 1e-5))
        f.write(short(large[order][:chest], 1e-5))
        f.write(short(o["rest"][order], 5e-5))
        f.write(short(o["edge"][order], 2e-5))
        f.write(short(o["arm"][order], 2e-5))
        for shade in shades:
            f.write(np.round(shade[order] * 255).astype("u1").tobytes())
        f.write(o["cloth"][order].astype("u1").tobytes())
        f.write(top4.astype("u1").tobytes())
        f.write(strong.astype("u1").tobytes())
        f.write(tri.astype("<u4").tobytes())
    print(len(order), "vertices,", len(tri), "triangles,", chest, "in the chest,", changing, "changing,", loose, "on the trunk")


def ancestors(b, parent):
    out = []
    while parent.get(b):
        b = parent[b]
        out.append(b)
    return out


main(sys.argv[2])
