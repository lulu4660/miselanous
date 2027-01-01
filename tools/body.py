"""Builds the dressed adult body of the demo from the MakeHuman base mesh and its shape targets (all CC0).

Usage: python3 tools/body.py <mpfb2 checkout> app/src/main/resources/body.bin      (needs numpy and scipy)
mpfb2 is https://github.com/makehumancommunity/mpfb2. Metres; x = body's left, y = up, z = forward.

Two surfaces are written: the clothes (made from MakeHuman's "tights" helper) and the skin that the clothes
leave free. The skin below the clothes is not part of the file.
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


def top_edge(p):
    """Distance to the edge of the sleeveless top, positive on the cloth. p is in the unposed frame."""
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
    front = smoothstep(-0.03, 0.03, z + 0.5 * (y - 0.50))
    low = 0.478 * (1 - front) + 0.452 * front
    u = np.minimum(x / 0.074, 1.6)
    neck = (low + 0.11 * u**4 - y) / np.sqrt(1 + 36 * u**6)
    side = np.interp(y, [0.20, 0.385, 0.42, 0.47, 0.52, 0.60], [0.22, 0.166, 0.139, 0.120, 0.114, 0.116])
    return np.minimum(neck, 0.85 * (side - x)), y - 0.118


def neighbours(quads, n):
    """Matrix that averages each vertex with those around it."""
    a = np.concatenate([quads, np.roll(quads, 1, 1)]).ravel()
    b = np.concatenate([np.roll(quads, 1, 1), quads]).ravel()
    m = sparse.csr_matrix((np.ones(len(a)), (a, b)), (n, n))
    m.data[:] = 1
    return sparse.diags(1 / np.maximum(np.asarray(m.sum(1)).ravel(), 1)) @ m


def fit_clothes(p, quads, skin, skin_normal):
    """Lays the top on the skin and makes the leggings an ordinary, opaque and smooth garment."""
    edge, hem = top_edge(p)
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
    # Neck, shoulders and back touch the skin; the front of the chest keeps its own shape.
    place, near = cKDTree(skin).query(q)
    gap = ((q - skin[near]) * skin_normal[near]).sum(1)
    chest = smoothstep(0.50, 0.46, p[:, 1]) * smoothstep(-0.01, 0.05, p[:, 2])
    touch = (1 - chest) * smoothstep(0.24, 0.30, p[:, 1])
    touch = np.maximum(touch, smoothstep(0.030, 0.010, np.abs(edge)) * (hem > 0.1)) * (place < 0.03)
    return q - (touch * (gap - 0.0012))[:, None] * skin_normal[near]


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

    parts = []
    for name, steps in (("helper-tights", 2), ("body", 1)):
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
        part = dict(rest=matrix @ bare[used], shapes=[matrix @ s[used] - ORIGIN for s in shapes],
                    weights=matrix @ weights[used], quads=quads)
        edge, hem = top_edge(part["rest"])
        if name != "body":
            change = fit_clothes(part["rest"], quads, skin, skin_normal) - part["rest"]
            arm = part["weights"][:, [2, 3, 5, 6]].sum(1) > 0.01
            edge = np.where(arm, -0.05, edge)
            part["shapes"] = [s + change for s in part["shapes"]]
        part["cloth"] = name != "body"
        nrm = normals(part["shapes"][0], quads)
        if part["cloth"]:
            part["edge"] = edge
            # The top lies over the leggings; both lie on the skin.
            lift = 0.0006 + 0.0016 * smoothstep(-0.002, 0.002, hem)
            lift -= 0.004 * smoothstep(0.0, -0.010, edge) * (hem > 0)
            part["shapes"] = [s + lift[:, None] * nrm for s in part["shapes"]]
            ankle = part["rest"][:, 1] > -0.72
            keep = (edge[quads] > -0.012).any(1) & ankle[quads].all(1)
        else:
            arm = part["weights"][:, [1, 2, 3, 4, 5, 6]].sum(1) > 0.5
            free = np.where((hem > -0.05) | arm, edge, 1.0)  # below the waist everything but the arms is covered
            part["edge"] = -edge
            keep = (free[quads] < 0.016).any(1)
        part["quads"] = quads[keep]
        parts.append(part)

    # One list of vertices, unused ones dropped.
    offset, out = 0, {k: [] for k in ("rest", "edge", "cloth", "weights", "quads", "s0", "s1", "s2")}
    for p in parts:
        used, quads = np.unique(p["quads"], return_inverse=True)
        out["quads"].append(quads.reshape(-1, 4) + offset)
        offset += len(used)
        for k in ("rest", "edge", "weights"):
            out[k].append(p[k][used])
        out["cloth"].append(np.full(len(used), p["cloth"]))
        for i in range(3):
            out[f"s{i}"].append(p["shapes"][i][used])
    o = {k: np.concatenate(x) for k, x in out.items()}
    base, quads = o["s0"], o["quads"]
    shades = [occlusion(x, normals(x, quads), quads) for x in (base, o["s1"], o["s2"])]
    # The arms move: what shades them now need not do so later.
    arms = o["weights"][:, 1:7].sum(1)
    shades = [np.minimum(x, 1 - 0.55 * arms) for x in shades]
    small, large = o["s1"] - base, o["s2"] - base
    # Volume that each step adds to one side, as a check against the sizes of NatuPy.
    cloth = o["cloth"][quads].all(1)
    for name, d, sign in (("small", small, -1), ("large", large, 1)):
        q = quads[cloth]
        area = 0.5 * np.cross(base[q[:, 2]] - base[q[:, 0]], base[q[:, 3]] - base[q[:, 1]])
        both = (area * d[q].mean(1)).sum()
        print(f"{name}: about {5e5 * both:.0f} mL per side")

    # First what changes with the chest, then the vertices next to it, whose normals change too.
    moves = np.abs(small).max(1) + np.abs(large).max(1) > 1e-5
    beside = np.zeros(len(base), bool)
    beside[quads[moves[quads].any(1)]] = True
    order = np.argsort(np.where(moves, 0, np.where(beside, 1, 2)), kind="stable")
    back = np.empty(len(order), int)
    back[order] = np.arange(len(order))
    chest, changing = int(moves.sum()), int((moves | beside).sum())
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
        f.write(struct.pack("<5I", len(order), len(tri), chest, changing, len(BONES)))
        f.write(np.array([heads[b] for b in BONES], "<f4").tobytes())
        f.write(short(base[order], 5e-5))
        f.write(short(small[order][:chest], 1e-5))
        f.write(short(large[order][:chest], 1e-5))
        f.write(short(o["rest"][order], 5e-5))
        f.write(short(o["edge"][order], 2e-5))
        for shade in shades:
            f.write(np.round(shade[order] * 255).astype("u1").tobytes())
        f.write(o["cloth"][order].astype("u1").tobytes())
        f.write(top4.astype("u1").tobytes())
        f.write(strong.astype("u1").tobytes())
        f.write(tri.astype("<u4").tobytes())
    print(len(order), "vertices,", len(tri), "triangles,", chest, "in the chest,", changing, "changing")


def ancestors(b, parent):
    out = []
    while parent.get(b):
        b = parent[b]
        out.append(b)
    return out


main(sys.argv[2])
