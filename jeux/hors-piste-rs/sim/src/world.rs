//! Port of ../hors-piste/src/world.js: the open map (three biomes, a road network carved into the
//! heightfield, baked surface/road grids) and its sampling functions.
//! Coordinates: x east, z south (north is -z), y up. Generation math is f64; grids are stored with
//! the same element types as the JS typed arrays (f32 / u8 / i32) so roundings match.

use crate::ground::{Ground, Surface};
use crate::noise::{
    Noise2D, clamp, create_noise_2d, fbm, hypot, hypot2, js_cos, js_sin, lerp, mulberry32, smoothstep,
};

pub struct MapSpec {
    pub size: f64,
    pub n: usize,
}
pub const MAP: MapSpec = MapSpec { size: 1000.0, n: 400 };

/// Biome ids (`biome` grid values), as `BIOME` in JS.
#[allow(non_snake_case)]
pub mod BIOME {
    pub const SNOW: u8 = 0;
    pub const ASPHALT: u8 = 1;
    pub const DIRT: u8 = 2;
}

/// Road type ids (`road_type` grid and `RoadPoint::ty`; 0 = no road), as `ROAD_TYPE` in JS.
#[allow(non_snake_case)]
pub mod ROAD_TYPE {
    pub const ASPHALT: u8 = 1;
    pub const DIRT: u8 = 2;
    pub const SNOW: u8 = 3;
}

/// Surface ids, same values as `S` in vehicles.js.
pub mod surf {
    use crate::ground::Surface;
    pub const ASPHALT: Surface = 0;
    pub const DIRT: Surface = 1;
    pub const SNOWROAD: Surface = 2;
    pub const GRASS: Surface = 3;
    pub const SAND: Surface = 4;
    pub const SNOW: Surface = 5;
    pub const ROCK: Surface = 6;
    pub const ICE: Surface = 7;
}
/// Road type -> surface id.
pub const ROAD_SURF: [Surface; 4] = [0, surf::ASPHALT, surf::DIRT, surf::SNOWROAD];
const ROAD_HALF: [f64; 4] = [0.0, 4.6, 4.2, 4.2];
/// Normalised road half width used by `roadDist` / `is_on_road`.
pub const ROAD_NORM_HALF: f64 = 4.2;

#[derive(Clone, Debug)]
pub struct RoadPoint {
    pub x: f64,
    pub z: f64,
    pub y: f64,
    /// Road type (JS `type`).
    pub ty: u8,
    pub tx: f64,
    pub tz: f64,
    /// Distance along the road (i * 2).
    pub s: f64,
}

#[derive(Clone, Debug)]
pub struct Road {
    pub name: String,
    pub closed: bool,
    pub pts: Vec<RoadPoint>,
    pub length: f64,
}

#[derive(Clone, Copy, Debug)]
pub struct Lake {
    pub x: f64,
    pub z: f64,
    pub r: f64,
    pub y: f64,
}

#[derive(Clone, Copy, Debug)]
pub struct Spawn {
    pub x: f64,
    pub z: f64,
    pub heading: f64,
    pub idx: usize,
}

/// The two noises `biomeWeights` needs, kept so it can be sampled after generation.
struct Biomes {
    nc: Noise2D,
    nd: Noise2D,
}

impl Biomes {
    fn weights(&self, x: f64, z: f64) -> [f64; 3] {
        let wob = fbm(&self.nd, x * 0.004, z * 0.004, 3) * 70.0;
        let snow = smoothstep(-60.0, -200.0, z + wob);
        let east = smoothstep(-70.0, 70.0, x + fbm(&self.nc, x * 0.005 + 9.0, z * 0.005, 2) * 60.0 - z * 0.25);
        [snow, (1.0 - snow) * east, (1.0 - snow) * (1.0 - east)]
    }
}

/// Grid geometry shared by the sampling functions.
#[derive(Clone, Copy)]
struct Dims {
    n: usize,
    v: usize,
    half: f64,
    cell: f64,
}

impl Dims {
    /// Clamped fractional grid coordinates and the cell index (JS `fx | 0`).
    fn locate(&self, x: f64, z: f64) -> (usize, f64, f64) {
        let lim = self.n as f64 - 1e-4;
        let fx = ((x + self.half) / self.cell).clamp(0.0, lim);
        let fz = ((z + self.half) / self.cell).clamp(0.0, lim);
        let (i, j) = (fx as usize, fz as usize);
        (j * self.v + i, fx - i as f64, fz - j as f64)
    }

    /// Height-like sample with the render mesh triangulation (diagonal (i,j)->(i+1,j+1)).
    fn sample_tri(&self, arr: &[f32], x: f64, z: f64) -> f64 {
        let (k, u, w) = self.locate(x, z);
        let (h00, h10, h01, h11) =
            (f64::from(arr[k]), f64::from(arr[k + 1]), f64::from(arr[k + self.v]), f64::from(arr[k + self.v + 1]));
        if u > w {
            h00 + (h10 - h00) * u + (h11 - h10) * w
        } else {
            h00 + (h11 - h01) * u + (h01 - h00) * w
        }
    }

    /// Nearest grid vertex (JS `Math.round` rounds half up).
    fn nearest_k(&self, x: f64, z: f64) -> usize {
        let n = self.n as f64;
        let j = ((z + self.half) / self.cell + 0.5).floor().clamp(0.0, n) as usize;
        let i = ((x + self.half) / self.cell + 0.5).floor().clamp(0.0, n) as usize;
        j * self.v + i
    }
}

pub struct World {
    pub n: usize,
    pub v: usize,
    pub cell: f64,
    pub half: f64,
    pub size: f64,
    pub heights: Vec<f32>,
    pub biome: Vec<u8>,
    pub bsnow: Vec<f32>,
    pub basph: Vec<f32>,
    pub bdirt: Vec<f32>,
    pub road_dist: Vec<f32>,
    pub road_type: Vec<u8>,
    /// Packed `road * 100000 + segment`, -1 = none.
    pub road_idx: Vec<i32>,
    /// Off-road surface id per vertex.
    pub ground: Vec<u8>,
    pub roads: Vec<Road>,
    /// Index of the main loop in `roads` (always 0).
    pub loop_idx: usize,
    pub lake: Option<Lake>,
    pub seed: u32,
    pub spawn: Spawn,
    biomes: Biomes,
}

/// JS `a.slice` smoothing: mean over a window, wrapping (closed) or clamping (open).
fn smooth(arr: &[f64], w: i64, closed: bool) -> Vec<f64> {
    let n = arr.len() as i64;
    (0..n)
        .map(|i| {
            let (mut s, mut c) = (0.0, 0.0);
            for k in -w..=w {
                let j = if closed { (i + k + n) % n } else { (i + k).clamp(0, n - 1) };
                s += arr[j as usize];
                c += 1.0;
            }
            s / c
        })
        .collect()
}

fn catmull(pts: &[[f64; 2]], closed: bool) -> Vec<[f64; 2]> {
    let step_len = 2.0;
    let n = pts.len() as i64;
    let p = |i: i64| pts[if closed { ((i + n) % n) as usize } else { i.clamp(0, n - 1) as usize }];
    let segs = if closed { n } else { n - 1 };
    let mut out = Vec::new();
    for s in 0..segs {
        let (p0, p1, p2, p3) = (p(s - 1), p(s), p(s + 1), p(s + 2));
        let l = hypot2(p2[0] - p1[0], p2[1] - p1[1]);
        let m = (l / step_len).ceil().max(2.0) as usize;
        for k in 0..m {
            let t = k as f64 / m as f64;
            let (t2, t3) = (t * t, t * t * t);
            let f = |a: f64, b: f64, c: f64, d: f64| {
                0.5 * (2.0 * b + (-a + c) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t2 + (-a + 3.0 * b - 3.0 * c + d) * t3)
            };
            out.push([f(p0[0], p1[0], p2[0], p3[0]), f(p0[1], p1[1], p2[1], p3[1])]);
        }
    }
    if !closed {
        out.push(pts[n as usize - 1]);
    }
    out
}

/// Clamp each sample of `y` to within `g` of its neighbour: forward pass then backward pass.
fn grade_limit(y: &mut [f64], g: f64) {
    for i in 1..y.len() {
        y[i] = clamp(y[i], y[i - 1] - g, y[i - 1] + g);
    }
    for i in (0..y.len().saturating_sub(1)).rev() {
        y[i] = clamp(y[i], y[i + 1] - g, y[i + 1] + g);
    }
}

fn make_road(ctrl: &[[f64; 2]], closed: bool, name: &str, biomes: &Biomes, dims: Dims, base: &[f32]) -> Road {
    let pts = catmull(ctrl, closed);
    // resample to uniform 2 m spacing
    let mut res = vec![pts[0]];
    let mut acc = 0.0;
    for b in &pts[1..] {
        let mut a = *res.last().unwrap();
        let mut d = hypot2(b[0] - a[0], b[1] - a[1]);
        while acc + d >= 2.0 {
            let t = (2.0 - acc) / d;
            let p = [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t];
            res.push(p);
            a = p;
            d = hypot2(b[0] - a[0], b[1] - a[1]);
            acc = 0.0;
        }
        acc += d;
    }
    let n = res.len();
    // per-point type from the biome
    let ty: Vec<u8> = res
        .iter()
        .map(|p| {
            let bw = biomes.weights(p[0], p[1]);
            if bw[0] > 0.5 {
                ROAD_TYPE::SNOW
            } else if bw[1] >= bw[2] {
                ROAD_TYPE::ASPHALT
            } else {
                ROAD_TYPE::DIRT
            }
        })
        .collect();
    // height profile: follow the land, smoothed, with a grade limit
    let mut hs: Vec<f64> = res.iter().map(|p| dims.sample_tri(base, p[0], p[1])).collect();
    hs = smooth(&hs, 18, closed);
    let max_grade = 0.11 * 2.0;
    for _ in 0..3 {
        grade_limit(&mut hs, max_grade);
        hs = smooth(&hs, 6, closed);
    }
    for _ in 0..3 {
        hs = smooth(&hs, 22, closed);
        grade_limit(&mut hs, max_grade);
    }
    let mut pts: Vec<RoadPoint> = (0..n)
        .map(|i| RoadPoint { x: res[i][0], z: res[i][1], y: hs[i], ty: ty[i], tx: 0.0, tz: 0.0, s: 0.0 })
        .collect();
    for i in 0..n {
        let (a, b) = if closed {
            (&pts[(i + n - 1) % n], &pts[(i + 1) % n])
        } else {
            (&pts[i.saturating_sub(1)], &pts[(i + 1).min(n - 1)])
        };
        let mut l = hypot2(b.x - a.x, b.z - a.z);
        if l == 0.0 {
            l = 1.0;
        }
        let (tx, tz) = ((b.x - a.x) / l, (b.z - a.z) / l);
        pts[i].tx = tx;
        pts[i].tz = tz;
        pts[i].s = (i * 2) as f64;
    }
    Road { name: name.to_string(), closed, pts, length: (n * 2) as f64 }
}

fn nearest_on(road: &Road, x: f64, z: f64) -> RoadPoint {
    let (mut bi, mut bd) = (0, f64::INFINITY);
    for (i, p) in road.pts.iter().enumerate() {
        let d = (p.x - x).powi(2) + (p.z - z).powi(2);
        if d < bd {
            bd = d;
            bi = i;
        }
    }
    road.pts[bi].clone()
}

/// Seed arithmetic of the JS (`seed * 7 + 3` etc. then `>>> 0`): wraps modulo 2^32.
fn derive(seed: u32, mul: u64, add: u64) -> u32 {
    (u64::from(seed) * mul + add) as u32
}

impl World {
    /// JS `createWorld(seed)`.
    pub fn new(seed: u32) -> World {
        let n = MAP.n;
        let v = n + 1;
        let size = MAP.size;
        let half = size / 2.0;
        let cell = size / n as f64;
        let dims = Dims { n, v, half, cell };
        let na = create_noise_2d(seed);
        let nb = create_noise_2d(derive(seed, 7, 3));
        let nc = create_noise_2d(derive(seed, 13, 5));
        let nd = create_noise_2d(derive(seed, 29, 1));
        let mut rnd = mulberry32(derive(seed, 101, 7));
        let biomes = Biomes { nc, nd };

        // ---------- base relief per biome, blended
        let base_height = |x: f64, z: f64, bw: &[f64; 3]| -> f64 {
            let r = x.abs().max(z.abs()) / half;
            // snow: ridged mountains
            let ridge = 1.0 - fbm(&na, x * 0.0045, z * 0.0045, 4).abs();
            let h_snow = 12.0 + ridge * ridge * 30.0 + fbm(&na, x * 0.0025 + 4.0, z * 0.0025, 2) * 14.0
                + fbm(&nb, x * 0.02, z * 0.02, 2) * 1.5;
            // asphalt: rolling green hills
            let h_asph = 6.0 + fbm(&nb, x * 0.0055, z * 0.0055, 4) * 16.0 + fbm(&biomes.nc, x * 0.018, z * 0.018, 2) * 2.5;
            // dirt: terraced mesas over a flat basin
            let m = fbm(&biomes.nc, x * 0.006 + 31.0, z * 0.006 - 17.0, 4);
            let mut mesa = smoothstep(0.2, 0.24, m) * (10.0 + fbm(&na, x * 0.01, z * 0.01, 2) * 4.0);
            let step = 3.2;
            let t = mesa / step;
            mesa = (t.floor() + smoothstep(0.35, 0.65, t - t.floor())) * step;
            let h_dirt = 3.0 + fbm(&na, x * 0.008 - 5.0, z * 0.008, 3) * 5.0 + mesa;
            let mut h = h_snow * bw[0] + h_asph * bw[1] + h_dirt * bw[2];
            // enclosing ridge at the map edge
            h += smoothstep(0.82, 0.99, r) * 55.0 * (0.7 + 0.3 * fbm(&biomes.nd, x * 0.01, z * 0.01, 2));
            h
        };

        let vv = v * v;
        let mut base = vec![0f32; vv];
        let mut biome = vec![0u8; vv];
        let (mut bsnow, mut basph, mut bdirt) = (vec![0f32; vv], vec![0f32; vv], vec![0f32; vv]);
        for j in 0..v {
            for i in 0..v {
                let x = -half + i as f64 * cell;
                let z = -half + j as f64 * cell;
                let k = j * v + i;
                let bw = biomes.weights(x, z);
                base[k] = base_height(x, z, &bw) as f32;
                bsnow[k] = bw[0] as f32;
                basph[k] = bw[1] as f32;
                bdirt[k] = bw[2] as f32;
                biome[k] = if bw[0] >= bw[1] && bw[0] >= bw[2] {
                    BIOME::SNOW
                } else if bw[1] >= bw[2] {
                    BIOME::ASPHALT
                } else {
                    BIOME::DIRT
                };
            }
        }
        let h0 = |x: f64, z: f64| dims.sample_tri(&base, x, z);

        // ---------- road network: a main loop through the three biomes + two cross roads
        let mut roads: Vec<Road> = Vec::new();
        let k_ctrl = 18;
        let loop_ctrl: Vec<[f64; 2]> = (0..k_ctrl)
            .map(|k| {
                let a = (k as f64 / k_ctrl as f64) * std::f64::consts::PI * 2.0;
                let rr = 300.0 + fbm(&nb, js_cos(a) * 3.0, js_sin(a) * 3.0, 2) * 120.0 + if k % 2 == 1 { 25.0 } else { -25.0 };
                [js_cos(a) * rr, js_sin(a) * rr]
            })
            .collect();
        roads.push(make_road(&loop_ctrl, true, "Grande boucle", &biomes, dims, &base));
        // cross roads, attached to the loop
        let (p_n, p_s, p_w, p_e) = {
            let l = &roads[0];
            (nearest_on(l, 10.0, -500.0), nearest_on(l, -30.0, 500.0), nearest_on(l, -500.0, 40.0), nearest_on(l, 500.0, -20.0))
        };
        let cross1 = make_road(
            &[
                [p_n.x, p_n.z],
                [p_n.x * 0.6 + 30.0, p_n.z * 0.6],
                [40.0, -60.0],
                [-20.0, 60.0],
                [p_s.x * 0.6 - 25.0, p_s.z * 0.6],
                [p_s.x, p_s.z],
            ],
            false,
            "Traversée nord-sud",
            &biomes,
            dims,
            &base,
        );
        let cross2 = make_road(
            &[
                [p_w.x, p_w.z],
                [p_w.x * 0.6, p_w.z * 0.6 - 30.0],
                [-60.0, -20.0],
                [60.0, 30.0],
                [p_e.x * 0.55, p_e.z * 0.55 + 25.0],
                [p_e.x, p_e.z],
            ],
            false,
            "Route des crêtes",
            &biomes,
            dims,
            &base,
        );
        roads.push(cross1);
        roads.push(cross2);
        // pin cross-road ends to the loop heights so junctions are seamless
        for (ri, ya, yb) in [(1, p_n.y, p_s.y), (2, p_w.y, p_e.y)] {
            let pts = &mut roads[ri].pts;
            let n = pts.len();
            for (i, p) in pts.iter_mut().enumerate() {
                let wa = 1.0 - smoothstep(0.0, 40.0, (i * 2) as f64);
                let wb = 1.0 - smoothstep(0.0, 40.0, ((n - 1 - i) * 2) as f64);
                p.y = lerp(lerp(p.y, ya, wa), yb, wb);
            }
            for _ in 0..2 {
                for i in 1..n {
                    pts[i].y = clamp(pts[i].y, pts[i - 1].y - 0.22, pts[i - 1].y + 0.22);
                }
                for i in (0..n - 1).rev() {
                    pts[i].y = clamp(pts[i].y, pts[i + 1].y - 0.22, pts[i + 1].y + 0.22);
                }
            }
        }

        // level crossings: where a road meets an earlier one, it takes that road's height there
        for r in 1..roads.len() {
            let (earlier, rest) = roads.split_at_mut(r);
            let road = &mut rest[0];
            let n = road.pts.len();
            let mut pins: Vec<(usize, f64, f64)> = Vec::new();
            for q in earlier.iter() {
                for (i, p) in road.pts.iter().enumerate() {
                    let (mut bd, mut by) = (f64::INFINITY, 0.0);
                    for qp in &q.pts {
                        let d = (qp.x - p.x).powi(2) + (qp.z - p.z).powi(2);
                        if d < bd {
                            bd = d;
                            by = qp.y;
                        }
                    }
                    if bd < 14.0 * 14.0 {
                        pins.push((i, by, bd.sqrt()));
                    }
                }
            }
            if pins.is_empty() {
                continue;
            }
            let mut target: Vec<f64> = road.pts.iter().map(|p| p.y).collect();
            let mut weight = vec![0f32; n]; // Float32Array in JS
            for &(pi, py, pd) in &pins {
                for k in -30i64..=30 {
                    let i = pi as i64 + k;
                    if i < 0 || i >= n as i64 {
                        continue;
                    }
                    let i = i as usize;
                    let w = (1.0 - smoothstep(0.0, 30.0, k.abs() as f64)) * (1.0 - smoothstep(4.0, 14.0, pd));
                    if w > f64::from(weight[i]) {
                        weight[i] = w as f32;
                        target[i] = py;
                    }
                }
            }
            for i in 0..n {
                road.pts[i].y = lerp(road.pts[i].y, target[i], f64::from(weight[i]));
            }
            let pts = &mut road.pts;
            for _ in 0..2 {
                for i in 1..n {
                    if f64::from(weight[i]) < 0.99 {
                        pts[i].y = clamp(pts[i].y, pts[i - 1].y - 0.24, pts[i - 1].y + 0.24);
                    }
                }
                for i in (0..n - 1).rev() {
                    if f64::from(weight[i]) < 0.99 {
                        pts[i].y = clamp(pts[i].y, pts[i + 1].y - 0.24, pts[i + 1].y + 0.24);
                    }
                }
            }
        }

        // ---------- frozen lake in the snow biome (flat basin of ice)
        let lake = {
            let mut best: Option<(f64, f64, f64)> = None;
            for _ in 0..400 {
                let x = (rnd.next() - 0.5) * 600.0;
                let z = -200.0 - rnd.next() * 220.0;
                if biomes.weights(x, z)[0] < 0.9 {
                    continue;
                }
                let mut dmin = f64::INFINITY;
                for r in &roads {
                    for p in r.pts.iter().step_by(3) {
                        dmin = dmin.min(hypot2(p.x - x, p.z - z));
                    }
                }
                if !(85.0..=150.0).contains(&dmin) {
                    continue;
                }
                if best.is_none_or(|b| dmin < b.2) {
                    best = Some((x, z, dmin));
                }
            }
            best.map(|(x, z, _)| Lake { x, z, r: 38.0, y: h0(x, z) - 1.5 })
        };

        // ---------- carve roads + bake the road/surface grid
        let mut road_dist = vec![99f32; vv];
        let mut road_type = vec![0u8; vv];
        let mut road_idx = vec![-1i32; vv];
        let mut road_h = vec![0f32; vv];
        let (shoulder, reach_max) = (11.0_f64, 34.0_f64);
        for (r, road) in roads.iter().enumerate() {
            let p = &road.pts;
            let np = p.len();
            let segs = if road.closed { np } else { np - 1 };
            for s in 0..segs {
                let (a, b) = (&p[s], &p[(s + 1) % np]);
                let hw = ROAD_HALF[a.ty as usize];
                let reach = hw + reach_max;
                let lo = |c: f64| (((c + half) / cell).floor().max(0.0)) as usize;
                let hi = |c: f64| (((c + half) / cell).ceil().min(n as f64)) as usize;
                let (i0, i1) = (lo(a.x.min(b.x) - reach), hi(a.x.max(b.x) + reach));
                let (j0, j1) = (lo(a.z.min(b.z) - reach), hi(a.z.max(b.z) + reach));
                let (ex, ez) = (b.x - a.x, b.z - a.z);
                let mut l2 = ex * ex + ez * ez;
                if l2 == 0.0 {
                    l2 = 1.0;
                }
                for j in j0..=j1 {
                    for i in i0..=i1 {
                        let x = -half + i as f64 * cell;
                        let z = -half + j as f64 * cell;
                        let k = j * v + i;
                        let t = clamp(((x - a.x) * ex + (z - a.z) * ez) / l2, 0.0, 1.0);
                        let (px, pz) = (a.x + ex * t, a.z + ez * t);
                        let d = hypot2(x - px, z - pz) / (hw / 4.2);
                        if d < f64::from(road_dist[k]) {
                            road_dist[k] = d as f32;
                            road_type[k] = a.ty;
                            road_idx[k] = (r * 100_000 + s) as i32;
                            road_h[k] = (a.y + (b.y - a.y) * t) as f32;
                        }
                    }
                }
            }
        }
        let mut heights = vec![0f32; vv];
        for k in 0..vv {
            let mut h = f64::from(base[k]);
            let d = f64::from(road_dist[k]);
            if d < 4.2 + reach_max {
                let crown = -0.012 * d.min(4.2).powi(2);
                let target = f64::from(road_h[k]) + crown;
                // shoulders: cut/fill slopes no steeper than ~1:2.5
                let sh = reach_max.min(shoulder.max((f64::from(base[k]) - target).abs() * 2.5));
                let w = 1.0 - smoothstep(4.2 + 0.8, 4.2 + sh, d);
                h = lerp(h, target, w);
            }
            if let Some(lk) = &lake {
                let (i, j) = (k % v, k / v);
                let x = -half + i as f64 * cell;
                let z = -half + j as f64 * cell;
                let dl = hypot2(x - lk.x, z - lk.z);
                if dl < lk.r + 18.0 {
                    h = lerp(h, lk.y, (1.0 - smoothstep(lk.r - 2.0, lk.r + 18.0, dl)) * smoothstep(10.0, 26.0, d));
                }
            }
            heights[k] = h as f32;
        }

        // ground surface per vertex (when off-road)
        let slope = |i: usize, j: usize| {
            let hx = f64::from(heights[j * v + (i + 1).min(n)]) - f64::from(heights[j * v + i.saturating_sub(1)]);
            let hz = f64::from(heights[(j + 1).min(n) * v + i]) - f64::from(heights[j.saturating_sub(1) * v + i]);
            hypot2(hx, hz) / (2.0 * cell)
        };
        let mut ground = vec![0u8; vv];
        for j in 0..v {
            for i in 0..v {
                let k = j * v + i;
                let x = -half + i as f64 * cell;
                let z = -half + j as f64 * cell;
                let mut s = match biome[k] {
                    BIOME::SNOW => surf::SNOW,
                    BIOME::ASPHALT => surf::GRASS,
                    _ if fbm(&nb, x * 0.03, z * 0.03, 2) > 0.05 => surf::SAND,
                    _ => surf::DIRT,
                };
                if slope(i, j) > 0.95 {
                    s = surf::ROCK;
                }
                if lake.is_some_and(|lk| hypot2(x - lk.x, z - lk.z) < lk.r) {
                    s = surf::ICE;
                }
                ground[k] = s;
            }
        }

        // spawn: on the loop, in the dirt/asphalt band, facing along the road
        let spawn = {
            let (mut best, mut score) = (0, f64::NEG_INFINITY);
            for (i, p) in roads[0].pts.iter().enumerate() {
                let bw = biomes.weights(p.x, p.z);
                let sc = -(bw[1] - 0.5).abs() - bw[0] * 2.0 - (p.z - 260.0).abs() * 0.002;
                if sc > score {
                    score = sc;
                    best = i;
                }
            }
            let p = &roads[0].pts[best];
            Spawn { x: p.x, z: p.z, heading: p.tx.atan2(p.tz), idx: best }
        };

        World {
            n, v, cell, half, size, heights, biome, bsnow, basph, bdirt, road_dist, road_type, road_idx, ground,
            roads, loop_idx: 0, lake, seed, spawn, biomes,
        }
    }

    fn dims(&self) -> Dims {
        Dims { n: self.n, v: self.v, half: self.half, cell: self.cell }
    }

    /// The main loop road.
    pub fn loop_road(&self) -> &Road {
        &self.roads[self.loop_idx]
    }

    /// Terrain height (render-mesh triangulation: `u > w` picks the (i+1,j) triangle).
    pub fn height_at(&self, x: f64, z: f64) -> f64 {
        self.dims().sample_tri(&self.heights, x, z)
    }

    /// Unit normal and height.
    pub fn normal_at(&self, x: f64, z: f64) -> ([f64; 3], f64) {
        let (k, u, w) = self.dims().locate(x, z);
        let hs = &self.heights;
        let (h00, h10, h01, h11) =
            (f64::from(hs[k]), f64::from(hs[k + 1]), f64::from(hs[k + self.v]), f64::from(hs[k + self.v + 1]));
        let (dhdx, dhdz, h) = if u > w {
            ((h10 - h00) / self.cell, (h11 - h10) / self.cell, h00 + (h10 - h00) * u + (h11 - h10) * w)
        } else {
            ((h11 - h01) / self.cell, (h01 - h00) / self.cell, h00 + (h11 - h01) * u + (h01 - h00) * w)
        };
        let l = hypot(&[dhdx, 1.0, dhdz]);
        ([-dhdx / l, 1.0 / l, -dhdz / l], h)
    }

    /// Bilinear road distance (normalised to a 4.2 m half width; 99 far from roads).
    pub fn road_dist_at(&self, x: f64, z: f64) -> f64 {
        let (k, u, w) = self.dims().locate(x, z);
        let d = &self.road_dist;
        let g = |i: usize| f64::from(d[i]);
        (g(k) * (1.0 - u) + g(k + 1) * u) * (1.0 - w) + (g(k + self.v) * (1.0 - u) + g(k + self.v + 1) * u) * w
    }

    pub fn surface_at(&self, x: f64, z: f64) -> Surface {
        let k = self.dims().nearest_k(x, z);
        if self.road_dist_at(x, z) < ROAD_NORM_HALF && self.road_type[k] != 0 {
            return ROAD_SURF[self.road_type[k] as usize];
        }
        self.ground[k]
    }

    pub fn biome_at(&self, x: f64, z: f64) -> u8 {
        self.biome[self.dims().nearest_k(x, z)]
    }

    /// Smooth biome weights [snow, asphalt, dirt].
    pub fn biome_weights(&self, x: f64, z: f64) -> [f64; 3] {
        self.biomes.weights(x, z)
    }

    pub fn is_on_road(&self, x: f64, z: f64, margin: f64) -> bool {
        self.road_dist_at(x, z) < ROAD_NORM_HALF + margin
    }
}

/// f32 view for the physics. Inherent `World::*_at` take and return f64; call these through
/// `Ground` (e.g. `&dyn Ground` or `Ground::height_at(&w, ..)`).
impl Ground for World {
    fn height_at(&self, x: f32, z: f32) -> f32 {
        World::height_at(self, f64::from(x), f64::from(z)) as f32
    }
    fn normal_at(&self, x: f32, z: f32) -> ([f32; 3], f32) {
        let (n, h) = World::normal_at(self, f64::from(x), f64::from(z));
        ([n[0] as f32, n[1] as f32, n[2] as f32], h as f32)
    }
    fn surface_at(&self, x: f32, z: f32) -> Surface {
        World::surface_at(self, f64::from(x), f64::from(z))
    }
}
