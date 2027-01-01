"""Sculpts the body of the demo (without the chest, which Bust.kt adds) and writes it as a mesh.

Usage: python3 tools/body.py app/src/main/resources/body.bin       (needs numpy)
Metres; x = body's left, y = up, z = forward. The shape is a smooth union of simple volumes.
"""
import struct
import sys

import numpy as np

# Height, half width, depth to the front, depth to the back of the trunk.
PROFILE = np.array([
    (-0.470, 0.168, 0.086, 0.108), (-0.400, 0.179, 0.094, 0.119), (-0.340, 0.179, 0.097, 0.118),
    (-0.280, 0.161, 0.093, 0.101), (-0.215, 0.130, 0.083, 0.079), (-0.150, 0.109, 0.076, 0.070),
    (-0.090, 0.117, 0.078, 0.081), (0.000, 0.135, 0.081, 0.096), (0.080, 0.140, 0.073, 0.098),
    (0.130, 0.134, 0.063, 0.092), (0.165, 0.113, 0.052, 0.080), (0.190, 0.086, 0.045, 0.068),
    (0.210, 0.063, 0.041, 0.058), (0.240, 0.049, 0.040, 0.049), (0.300, 0.045, 0.040, 0.045),
    (0.380, 0.046, 0.043, 0.047)])
# Middle line and radius of the arm, from the shoulder to the hand.
ARM = np.array([
    (0.110, 0.149, -0.018, 0.027), (0.143, 0.118, -0.017, 0.0375), (0.160, 0.070, -0.016, 0.0365),
    (0.174, 0.010, -0.016, 0.0325), (0.189, -0.060, -0.018, 0.0292), (0.204, -0.130, -0.018, 0.0262),
    (0.216, -0.185, -0.008, 0.0268), (0.230, -0.250, 0.008, 0.0238), (0.243, -0.320, 0.026, 0.0190),
    (0.249, -0.370, 0.038, 0.0178), (0.252, -0.420, 0.048, 0.0230), (0.250, -0.480, 0.058, 0.0190),
    (0.246, -0.525, 0.064, 0.0110)])


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def bump(x, w):
    return np.exp(-x * x / (2 * w * w))


def hermite(k, v, y):
    """Smooth curve through the values v at the knots k."""
    i = np.clip(np.searchsorted(k, y) - 1, 0, len(k) - 2)
    m = np.gradient(v, k, axis=0)
    h = (k[i + 1] - k[i])[:, None]
    t = np.clip((y - k[i])[:, None] / h, 0, 1)
    return ((2 * t**3 - 3 * t**2 + 1) * v[i] + (t**3 - 2 * t**2 + t) * h * m[i]
            + (3 * t**2 - 2 * t**3) * v[i + 1] + (t**3 - t**2) * h * m[i + 1])


def union(a, b, k):
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * h * k / 6


def cone(p, a, b, ra, rb):
    a, b = np.array(a), np.array(b)
    d = b - a
    t = np.clip(sum((p[i] - a[i]) * d[i] for i in range(3)) / (d @ d), 0, 1)
    return np.sqrt(sum((p[i] - a[i] - t * d[i])**2 for i in range(3))) - (ra + (rb - ra) * t)


def trunk(x, y, z, axes):
    w, front, back = (c[None, :, None] for c in hermite(PROFILE[:, 0], PROFILE[:, 1:], axes[1]).T)
    angle = np.arctan2(x, z)
    depth = np.where(z >= 0, front, back)
    n = 2.25
    r = ((np.abs(np.sin(angle)) / w)**n + (np.abs(np.cos(angle)) / depth)**n)**(-1 / n)
    a, behind = np.abs(angle), np.pi - np.abs(angle)
    r += 0.006 * bump(y - 0.085, 0.045) * bump(behind - 0.85, 0.26)  # shoulder blades
    r -= 0.008 * bump(behind, 0.12) * bump(y + 0.04, 0.16)  # spine
    r += 0.004 * bump(behind - 0.33, 0.14) * bump(y + 0.15, 0.10)  # muscles along it
    r -= 0.0030 * bump(a, 0.09) * bump(y + 0.15, 0.07)  # middle of the belly
    r -= 0.0025 * bump(a - 0.62, 0.10) * bump(y + 0.17, 0.07)  # its sides
    r -= 0.006 * bump(y - 0.174, 0.010) * bump(a, 0.14)  # notch of the neck
    d = np.sqrt(x * x + z * z) - r
    g = np.sqrt(sum(c * c for c in np.gradient(d, *axes)))
    d = d / np.maximum(g, 1)
    return np.maximum(d, np.maximum(axes[1][0] + 0.02 - y, y - 0.37))


def sculpt(axes):
    x, y, z = np.meshgrid(*axes, indexing="ij")
    p = (np.abs(x), y, z)
    body = trunk(x, y, z, axes)
    for a, b, ra, rb, k in [
        ((.022, .262, -.026), (.118, .168, -.026), .016, .015, .050),  # trapezius
        ((.012, .170, .040), (.046, .300, -.004), .0075, .010, .014),  # front muscles of the neck
        ((.016, .1640, .0475), (.065, .170, .0425), .0075, .0065, .012),  # collarbone
        ((.065, .170, .0425), (.112, .163, .008), .0065, .0050, .018),
        ((.050, .088, .038), (.142, .108, .014), .026, .024, .050),  # chest muscle up to the armpit
        ((.105, .030, -.050), (.140, .085, -.036), .030, .024, .050),  # broad back muscle
        ((.072, -.335, -.056), (.082, -.375, -.052), .078, .080, .045),  # seat
        ((.090, -.390, .000), (.092, -.700, .004), .090, .066, .040),  # thighs
    ]:
        body = union(body, cone(p, a, b, ra, rb), k)
    # The arm follows a smooth line, so that it has no bumps at the joints.
    t = np.linspace(0, len(ARM) - 1, 64)
    line = hermite(np.arange(len(ARM)), ARM, t)
    arm = np.full_like(x, 9.0)
    for q, r in zip(line, line[1:]):
        arm = np.minimum(arm, cone(p, q[:3], r[:3], q[3], r[3]))
    return body, arm, union(body, arm, 0.045)


def surface_nets(f, axes):
    """One vertex per cell that the surface crosses, one quad per grid edge that it crosses."""
    inside = f < 0
    shape = tuple(n - 1 for n in f.shape)
    total, count = np.zeros(shape + (3,)), np.zeros(shape)
    for axis in range(3):
        lo = [slice(None)] * 3
        hi = [slice(None)] * 3
        lo[axis], hi[axis] = slice(0, -1), slice(1, None)
        a, b = f[tuple(lo)], f[tuple(hi)]
        cross = inside[tuple(lo)] != inside[tuple(hi)]
        t = np.where(cross, a / np.where(cross, a - b, 1), 0)
        u, v = [i for i in range(3) if i != axis]
        for du in (0, 1):
            for dv in (0, 1):
                s = [slice(None)] * 3
                s[u] = slice(du, f.shape[u] - 1 + du)
                s[v] = slice(dv, f.shape[v] - 1 + dv)
                c = cross[tuple(s)]
                count += c
                total[..., axis] += c * t[tuple(s)]
                total[..., u] += c * du
                total[..., v] += c * dv
    used = count > 0
    number = np.full(shape, -1)
    number[used] = np.arange(used.sum())
    cell = np.argwhere(used)
    frac = total[used] / count[used][:, None]
    position = np.stack([axes[i][cell[:, i]] + frac[:, i] * np.diff(axes[i])[cell[:, i]] for i in range(3)], 1)
    triangles = []
    for axis in range(3):
        u, v = (axis + 1) % 3, (axis + 2) % 3
        lo = [slice(1, -1)] * 3
        hi = [slice(1, -1)] * 3
        lo[axis], hi[axis] = slice(0, -1), slice(1, None)
        a, b = inside[tuple(lo)], inside[tuple(hi)]
        for first, flip in ((a & ~b, False), (~a & b, True)):
            at = np.argwhere(first)
            at[:, u] += 1
            at[:, v] += 1
            def corner(du, dv):
                c = at.copy()
                c[:, u] -= du
                c[:, v] -= dv
                return number[c[:, 0], c[:, 1], c[:, 2]]
            q = [corner(1, 1), corner(0, 1), corner(0, 0), corner(1, 0)]
            if flip:
                q.reverse()
            triangles += [np.stack([q[0], q[1], q[2]], 1), np.stack([q[0], q[2], q[3]], 1)]
    return position, np.concatenate(triangles)


def sample(f, axes, q):
    """Trilinear lookup of a grid at points q."""
    i, t = [], []
    for k in range(3):
        n = np.clip(np.searchsorted(axes[k], q[:, k]) - 1, 0, len(axes[k]) - 2)
        i.append(n)
        t.append(np.clip((q[:, k] - axes[k][n]) / (axes[k][n + 1] - axes[k][n]), 0, 1))
    out = 0
    for c in np.ndindex(2, 2, 2):
        w = np.prod([t[k] if c[k] else 1 - t[k] for k in range(3)], axis=0)
        out = out + w * f[i[0] + c[0], i[1] + c[1], i[2] + c[2]]
    return out


def main(path):
    # Finer rows across the chest, where Bust.kt makes the fold.
    y = [-0.60]
    while y[-1] < 0.385:
        y.append(y[-1] + 0.0058 - 0.0031 * float(bump(y[-1] + 0.055, 0.045)))
    side = np.arange(0.0022, 0.295, 0.0050)
    axes = [np.concatenate([-side[::-1], side]), np.array(y), np.arange(-0.180, 0.150, 0.0050)]
    body, arm, f = sculpt(axes)
    v, tri = surface_nets(f, axes)
    for _ in range(3):  # pull the vertices onto the surface
        g = np.stack([sample(c, axes, v) for c in np.gradient(f, *axes)], 1)
        v -= (sample(f, axes, v) / np.maximum((g * g).sum(1), 0.25))[:, None] * g
    n = g / np.linalg.norm(g, axis=1)[:, None]
    # Light that reaches the surface: how much free space there is along the normal.
    shade = sum(0.62**i * np.maximum(0, d - sample(f, axes, v + n * d)) / d
                for i, d in enumerate((0.008, 0.016, 0.030, 0.050)))
    shade = np.clip(shade / sum(0.62**i for i in range(4)) * 1.5, 0, 1)
    nearer = sample(arm, axes, v) - sample(body, axes, v)  # > 0 on the trunk
    chest = smoothstep(0.000, 0.020, nearer)
    # Distance to the edge of the top, positive inside.
    x = np.abs(v[:, 0])
    u = np.minimum(x / 0.070, 1.5)
    neck = (0.108 + 0.1 * u**4 - v[:, 1]) / np.sqrt(1 + 30 * u**6)
    hole = 0.116 + 0.07 * (1 - smoothstep(0.02, 0.11, v[:, 1])) - x
    edge = np.minimum(np.minimum(neck, hole), np.minimum(0.9 * (nearer - 0.004), v[:, 1] + 0.225))
    assert len(v) < 65536, len(v)
    with open(path, "wb") as out:
        out.write(struct.pack("<II", len(v), len(tri)))
        out.write(np.round(v * 20000).astype("<i2").tobytes())
        out.write(np.round(np.clip(edge, -0.5, 0.5) * 20000).astype("<i2").tobytes())
        out.write(np.round(chest * 255).astype("u1").tobytes())
        out.write(np.round(shade * 255).astype("u1").tobytes())
        out.write(tri.astype("<u2").tobytes())
    print(len(v), "vertices,", len(tri), "triangles")


main(sys.argv[1])
