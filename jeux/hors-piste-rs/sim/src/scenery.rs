//! Scenery placement: port of `../hors-piste/src/gfx/vegetation.js` (`createVegetation`:
//! trees, cacti, rocks, outcrops, bushes, grass, flowers, roadside posts, the obstacle list and
//! the `spots`) and of `placeRoadProps` (`gfx/objects.js`: the physical roadside props).
//!
//! Same random sequence (mulberry32(911), every `rnd()` call in JS order), no rendering: the result
//! is, per render group (kind + model variant), the list of instances in JS push order. The JS
//! draws one instanced mesh per chunk; [`Group::buckets`] reproduces that bucketing and
//! [`Instance::matrix`] the instance matrix (`Euler(tilt, rot, tilt2)`, scale `(s, sy ?? s, s)`).
//! Not libm-exact: `powf` (rock size, sRGB) and `atan2` (post rotation, road-prop turn) use std, V8's
//! can differ in the last bit; `sin`/`cos` are the V8-exact ones. Golden data: `golden/dump-scenery.mjs`, test: `tests/scenery.rs`.

use crate::noise::{Mulberry32, js_cos, js_sin, mulberry32};
use crate::physics::{Obstacle, ObstacleKind, ObstacleShape};
use crate::world::{ROAD_TYPE, RoadPoint, World};

/// Quality tier fields vegetation.js reads (`main.js` QUALITY).
#[derive(Clone, Copy, Debug)]
pub struct Quality {
    pub trees: u32,
    pub grass: u32,
    /// JS `treeShadows !== false`: the firs' and trees' shadow pass (low tier: off).
    pub tree_shadows: bool,
}
impl Quality {
    pub const HIGH: Quality = Quality { trees: 2600, grass: 5000, tree_shadows: true };
    pub const MEDIUM: Quality = Quality { trees: 2000, grass: 3600, tree_shadows: true };
    pub const LOW: Quality = Quality { trees: 1100, grass: 1500, tree_shadows: false };
}

/// A model variant as `assetProps.js` computes it: height, width and `rLow` (widest radial reach of
/// the vertices below 40 % of the height).
#[derive(Clone, Copy, Debug)]
pub struct Variant {
    pub name: &'static str,
    pub h: f64,
    pub w: f64,
    pub r_low: f64,
}

/// Variants per model kind, in the order vegetation.js asks for them (the per-chunk pick indexes it).
#[derive(Clone, Copy, Debug)]
pub struct VariantTable {
    pub pine: &'static [Variant],
    pub tree: &'static [Variant],
    /// Ferns and agaves (same models, different colours).
    pub bush: &'static [Variant],
    pub rock: &'static [Variant],
    pub mesa: &'static [Variant],
    pub cactus: &'static [Variant],
}

// Generated from golden/scenery/variants.json (golden/dump-scenery.mjs, from props.gen.js).
const PINE: &[Variant] = &[
    Variant { name: "TreeV1", h: 10.794, w: 6.377, r_low: 3.4130476108488756 },
    Variant { name: "TreeV2", h: 11.263, w: 6.821, r_low: 3.775837576539066 },
    Variant { name: "TreeV3", h: 10.545, w: 6.782, r_low: 3.5827714812110494 },
];
const TREE: &[Variant] = &[
    Variant { name: "TreeR1", h: 7.448, w: 6.313, r_low: 2.9943635231663874 },
    Variant { name: "TreeR2", h: 8.044, w: 6.281, r_low: 1.014179920669059 },
];
const BUSH: &[Variant] = &[
    Variant { name: "Clump2", h: 0.872, w: 2.092, r_low: 0.3310324066724294 },
    Variant { name: "Clump5", h: 0.722, w: 1.875, r_low: 0.3962994412963679 },
    Variant { name: "Clump6", h: 0.722, w: 1.924, r_low: 0.31923186469076803 },
];
const ROCK: &[Variant] = &[
    Variant { name: "RG1", h: 2.377, w: 2.91, r_low: 1.5841666441006839 },
    Variant { name: "RG2", h: 1.461, w: 2.575, r_low: 1.3214678906028903 },
    Variant { name: "RG3", h: 1.457, w: 1.914, r_low: 1.102689517781331 },
];
const MESA: &[Variant] = &[
    Variant { name: "MRock1", h: 3.933, w: 5.125, r_low: 2.9961716083548455 },
    Variant { name: "MRock3", h: 3.943, w: 5.354, r_low: 2.7036419460892724 },
    Variant { name: "MRock4", h: 3.966, w: 4.853, r_low: 2.5854082118862034 },
];
const CACTUS: &[Variant] = &[
    Variant { name: "cactus_2", h: 2.903, w: 1.9, r_low: 0.6548776114501385 },
    Variant { name: "cactus_7", h: 4.114, w: 1.94, r_low: 0.9885678306287761 },
    Variant { name: "cactus_9", h: 4.117, w: 1.755, r_low: 0.6148391970780108 },
];

impl VariantTable {
    /// The licensed models of `src/assets/props.gen.js`.
    pub const BUILTIN: VariantTable = VariantTable { pine: PINE, tree: TREE, bush: BUSH, rock: ROCK, mesa: MESA, cactus: CACTUS };
}
impl Default for VariantTable {
    fn default() -> Self {
        Self::BUILTIN
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum GroupKind {
    FirSnow,
    FirGreen,
    Tree,
    Cactus,
    Fern,
    Agave,
    Rock,
    Outcrop,
    GrassGreen,
    GrassDry,
    Flower,
    /// Reflector posts on asphalt (road type 1).
    PostReflector,
    /// Wooden fence posts on dirt (road type 2).
    PostFence,
    /// Striped poles on snow roads (road type 3).
    PostSnowPole,
}
impl GroupKind {
    /// Name used by the golden dump.
    pub fn name(self) -> &'static str {
        match self {
            GroupKind::FirSnow => "firSnow",
            GroupKind::FirGreen => "fir",
            GroupKind::Tree => "tree",
            GroupKind::Cactus => "cactus",
            GroupKind::Fern => "fern",
            GroupKind::Agave => "agave",
            GroupKind::Rock => "rock",
            GroupKind::Outcrop => "outcrop",
            GroupKind::GrassGreen => "grassGreen",
            GroupKind::GrassDry => "grassDry",
            GroupKind::Flower => "flower",
            GroupKind::PostReflector => "reflector",
            GroupKind::PostFence => "fence",
            GroupKind::PostSnowPole => "snowPole",
        }
    }
}

/// One instance. `s`, `sy`, `rot`, `tilt`, `tilt2` are the JS values: matrix = compose(position,
/// quaternion(Euler(tilt, rot, tilt2)), scale (s, sy ?? s, s)).
#[derive(Clone, Copy, Debug)]
pub struct Instance {
    pub x: f64,
    pub y: f64,
    pub z: f64,
    pub s: f64,
    pub sy: Option<f64>,
    pub rot: f64,
    pub tilt: f64,
    pub tilt2: f64,
    /// Per-instance colour (linear, as THREE stores it in `instanceColor`), if the group has one.
    pub color: Option<[f32; 3]>,
}

impl Instance {
    /// Column-major 4x4 instance matrix (THREE `Matrix4.compose`), stored as f32 like `instanceMatrix`.
    pub fn matrix(&self) -> [f32; 16] {
        // Euler 'XYZ' -> quaternion
        let (c1, c2, c3) = (js_cos(self.tilt / 2.0), js_cos(self.rot / 2.0), js_cos(self.tilt2 / 2.0));
        let (s1, s2, s3) = (js_sin(self.tilt / 2.0), js_sin(self.rot / 2.0), js_sin(self.tilt2 / 2.0));
        let qx = s1 * c2 * c3 + c1 * s2 * s3;
        let qy = c1 * s2 * c3 - s1 * c2 * s3;
        let qz = c1 * c2 * s3 + s1 * s2 * c3;
        let qw = c1 * c2 * c3 - s1 * s2 * s3;
        let (x2, y2, z2) = (qx + qx, qy + qy, qz + qz);
        let (xx, xy, xz) = (qx * x2, qx * y2, qx * z2);
        let (yy, yz, zz) = (qy * y2, qy * z2, qz * z2);
        let (wx, wy, wz) = (qw * x2, qw * y2, qw * z2);
        let (sx, sy, sz) = (self.s, self.sy.unwrap_or(self.s), self.s);
        let m = [
            (1.0 - (yy + zz)) * sx, (xy + wz) * sx, (xz - wy) * sx, 0.0,
            (xy - wz) * sy, (1.0 - (xx + zz)) * sy, (yz + wx) * sy, 0.0,
            (xz + wy) * sz, (yz - wx) * sz, (1.0 - (xx + yy)) * sz, 0.0,
            self.x, self.y, self.z, 1.0,
        ];
        m.map(|v| v as f32)
    }
}

/// One render group: all instances of a model variant (or tuft / flower / post) with one material class.
#[derive(Clone, Debug)]
pub struct Group {
    pub kind: GroupKind,
    /// Model variant name ("" for tufts, flowers and posts).
    pub variant: &'static str,
    /// Chunk size (m) of the JS instanced meshes: 70 for the asset models, 50 grass/flowers, 80 posts.
    pub chunk: f64,
    /// Draw distance as a share of the fog distance (`userData.reach`).
    pub reach: f32,
    /// Casts shadows (JS `castShadow`).
    pub cast: bool,
    /// JS push order (per variant: the order of the item list).
    pub instances: Vec<Instance>,
}

impl Group {
    /// The chunk key of an instance (JS `floor(x / chunk), floor(z / chunk)`).
    pub fn chunk_key(&self, it: &Instance) -> (i64, i64) {
        ((it.x / self.chunk).floor() as i64, (it.z / self.chunk).floor() as i64)
    }
    /// Instance indices per chunk (one JS InstancedMesh each), buckets in first-appearance order,
    /// indices in push order. Concatenated, this is the instance order of the JS meshes.
    pub fn buckets(&self) -> Vec<((i64, i64), Vec<usize>)> {
        let mut out: Vec<((i64, i64), Vec<usize>)> = Vec::new();
        let mut at = std::collections::HashMap::new();
        for (i, it) in self.instances.iter().enumerate() {
            let key = self.chunk_key(it);
            let b = *at.entry(key).or_insert_with(|| {
                out.push((key, Vec::new()));
                out.len() - 1
            });
            out[b].1.push(i);
        }
        out
    }
}

/// Result of [`place_scenery`].
#[derive(Clone, Debug)]
pub struct Scenery {
    pub groups: Vec<Group>,
    /// Physics obstacles in JS order (firs snow, firs green, trees, cacti, big rocks, outcrops; each
    /// list in variant-major order, as `per.flat()`).
    pub obstacles: Vec<Obstacle>,
    /// One example of each model near a road (JS `spots`), in JS key order.
    pub spots: Vec<(&'static str, f64, f64)>,
}
impl Scenery {
    pub fn group(&self, kind: GroupKind, variant: &str) -> Option<&Group> {
        self.groups.iter().find(|g| g.kind == kind && g.variant == variant)
    }
    pub fn spot(&self, key: &str) -> Option<(f64, f64)> {
        self.spots.iter().find(|s| s.0 == key).map(|s| (s.1, s.2))
    }
}

/// A raw placement (JS item object), then its `sized()` result. 0 = JS undefined for th / tw /
/// thick / squash.
#[derive(Clone, Copy, Default)]
struct Item {
    x: f64,
    z: f64,
    y: f64,
    s: f64,
    rot: f64,
    sink: f64,
    th: f64,
    tw: f64,
    thick: f64,
    squash: f64,
    tilt: f64,
    slope: f64,
    biome: usize,
    hue: f64,
    dry: bool,
    // sized():
    hh: f64,
    ww: f64,
    r_low: f64,
    sy: Option<f64>,
}

#[allow(clippy::approx_constant)] // the JS literal 6.28, not tau
const SIX28: f64 = 6.28;

/// JS ToInt32 of an integral double.
fn to_int32(v: f64) -> i32 {
    if !v.is_finite() {
        return 0;
    }
    let m = v.trunc().rem_euclid(4_294_967_296.0);
    (m as u64 as u32) as i32
}

/// `c.set('#rrggbb')` in THREE with colour management: sRGB -> linear, stored as f32.
fn hex_linear(hex: u32) -> [f32; 3] {
    let ch = |sh: u32| {
        let c = f64::from((hex >> sh) & 255) / 255.0;
        (if c < 0.04045 { c * 0.0773993808 } else { (c * 0.9478672986 + 0.0521327014).powf(2.4) }) as f32
    };
    [ch(16), ch(8), ch(0)]
}

const PETALS: [u32; 5] = [0xf6f1e6, 0xffd44a, 0xc98bdc, 0xff8a6a, 0x8fb8ff];
const TREE_TINT: [u32; 3] = [0xbceeff, 0xc8f2f0, 0xb0e4f4];
const ROCK_TINT: [u32; 3] = [0xb8c2d6, 0xc8c0b0, 0xe8a878];

fn lush(x: f64, z: f64) -> f64 {
    js_sin(x * 0.013 + js_cos(z * 0.011) * 2.0) * 0.5 + 0.5
}

/// JS `h2` of the tree tints.
fn h2(x: f64, z: f64) -> f64 {
    let v = js_sin(x * 12.9898 + z * 78.233) * 43758.5453;
    v - v.floor()
}

struct Ctx<'a> {
    world: &'a World,
    rnd: Mulberry32,
    half: f64,
    road_pts: Vec<&'a RoadPoint>,
}

impl Ctx<'_> {
    fn free(&self, x: f64, z: f64, m: f64) -> bool {
        self.world.road_dist_at(x, z) > m
    }
    fn sample(&mut self, near_share: f64, max_off: f64) -> (f64, f64) {
        let half = self.half;
        if self.rnd.next() < near_share {
            let p = self.road_pts[(self.rnd.next() * self.road_pts.len() as f64).floor() as usize];
            let off = (5.0 + self.rnd.next() * self.rnd.next() * max_off) * (if self.rnd.next() < 0.5 { -1.0 } else { 1.0 });
            let along = (self.rnd.next() - 0.5) * 4.0;
            return (
                (-half).max(half.min(p.x - p.tz * off + p.tx * along)),
                (-half).max(half.min(p.z + p.tx * off + p.tz * along)),
            );
        }
        let x = (self.rnd.next() * 2.0 - 1.0) * half;
        let z = (self.rnd.next() * 2.0 - 1.0) * half;
        (x, z)
    }
    fn pick(&mut self, count: f64, tries: usize, near_share: f64, mut accept: impl FnMut(&mut Self, f64, f64) -> Option<Item>) -> Vec<Item> {
        let mut out = Vec::new();
        let mut k = 0;
        while k < tries && (out.len() as f64) < count {
            let (x, z) = self.sample(near_share, 60.0);
            if let Some(it) = accept(self, x, z) {
                out.push(it);
            }
            k += 1;
        }
        out
    }
    /// How far the ground falls below (x, z) within radius r (8 samples).
    fn drop_around(&self, x: f64, z: f64, r: f64) -> f64 {
        let h0 = self.world.height_at(x, z);
        let mut d = 0.0_f64;
        for k in 0..8 {
            let a = f64::from(k) * 0.785;
            d = d.max(h0 - self.world.height_at(x + js_cos(a) * r, z + js_sin(a) * r));
        }
        d
    }
}

/// `sized()`: per-chunk variant pick and scale; one list per variant.
fn sized(list: &[Item], vs: &[Variant]) -> Vec<Vec<Item>> {
    let mut per: Vec<Vec<Item>> = vs.iter().map(|_| Vec::new()).collect();
    let mut salt = vs.len() as i32;
    let names = vs.iter().map(|v| v.name).collect::<Vec<_>>().join(",");
    for c in names.chars() {
        salt = salt.wrapping_mul(31).wrapping_add(c as i32);
    }
    const VCH: f64 = 70.0;
    for it in list {
        // JS doubles: the last product exceeds 2^53 and rounds before the xor's ToInt32
        let a = to_int32((it.x / VCH).floor() * 73_856_093.0);
        let b = to_int32((it.z / VCH).floor() * 19_349_663.0);
        let c = to_int32(f64::from(salt) * 83_492_791.0);
        let k = (a ^ b ^ c) as u32;
        let vi = (k % vs.len() as u32) as usize;
        let v = &vs[vi];
        let sc = if it.th != 0.0 { it.th / v.h } else { it.tw / v.w };
        let squash = if it.squash != 0.0 { it.squash } else { 1.0 };
        let thick = if it.thick != 0.0 { it.thick } else { 1.0 };
        let hh = v.h * sc * squash;
        let ww = v.w * sc * thick;
        let mut o = *it;
        o.y = it.y - (it.sink * hh + it.slope * ww * 0.5).min(hh * 0.5);
        o.s = sc * thick;
        o.sy = if it.squash != 0.0 || it.thick != 0.0 { Some(sc * squash) } else { None };
        o.hh = hh;
        o.ww = ww;
        o.r_low = v.r_low * sc * thick;
        per[vi].push(o);
    }
    per
}

type ColorFn<'a> = &'a dyn Fn(&Item) -> Option<[f32; 3]>;

fn instance(it: &Item, color: Option<[f32; 3]>) -> Instance {
    Instance { x: it.x, y: it.y, z: it.z, s: it.s, sy: it.sy, rot: it.rot, tilt: it.tilt, tilt2: 0.0, color }
}

/// One group per non-empty variant list (JS `addV`); returns the flattened list (`per.flat()`).
fn add_v(groups: &mut Vec<Group>, kind: GroupKind, vs: &[Variant], per: &[Vec<Item>], reach: f32, cast: bool, color: ColorFn) -> Vec<Item> {
    for (k, list) in per.iter().enumerate() {
        if !list.is_empty() {
            groups.push(Group {
                kind,
                variant: vs[k].name,
                chunk: 70.0,
                reach,
                cast,
                instances: list.iter().map(|it| instance(it, color(it))).collect(),
            });
        }
    }
    per.iter().flatten().copied().collect()
}

/// A group without variants (tufts, flowers, posts); the JS `add()`.
fn add_plain(groups: &mut Vec<Group>, kind: GroupKind, chunk: f64, reach: f32, list: &[Item], color: ColorFn) {
    if !list.is_empty() {
        groups.push(Group { kind, variant: "", chunk, reach, cast: false, instances: list.iter().map(|it| instance(it, color(it))).collect() });
    }
}

/// Port of `createVegetation(world, quality)` (placement, obstacles and spots).
pub fn place_scenery(world: &World, quality: &Quality, variants: &VariantTable) -> Scenery {
    let mut cx = Ctx {
        world,
        rnd: mulberry32(911),
        half: world.half - 8.0,
        road_pts: world.roads.iter().flat_map(|r| r.pts.iter()).collect(),
    };
    let trees_q = f64::from(quality.trees);
    let grass_q = f64::from(quality.grass);

    // --- pines: snow biome and the upper hills
    let mut pines_snow = cx.pick(trees_q * 0.45, 40000, 0.45, |c, x, z| {
        let bw = c.world.biome_weights(x, z);
        if bw[0] < 0.5 || !c.free(x, z, 9.0) || c.world.normal_at(x, z).0[1] < 0.82 {
            return None;
        }
        if c.rnd.next() > 0.35 + lush(x, z) * 0.5 {
            return None;
        }
        Some(Item { x, z, y: c.world.height_at(x, z) - 0.2, s: 0.8 + c.rnd.next() * 0.7, rot: c.rnd.next() * SIX28, ..Item::default() })
    });
    let mut pines_green = cx.pick(trees_q * 0.2, 30000, 0.45, |c, x, z| {
        let bw = c.world.biome_weights(x, z);
        if bw[1] < 0.5 || !c.free(x, z, 9.0) || c.world.normal_at(x, z).0[1] < 0.85 {
            return None;
        }
        if lush(x, z) < 0.55 || c.rnd.next() > 0.5 {
            return None;
        }
        Some(Item { x, z, y: c.world.height_at(x, z) - 0.2, s: 0.8 + c.rnd.next() * 0.6, rot: c.rnd.next() * SIX28, ..Item::default() })
    });
    let mut trees = cx.pick(trees_q * 0.35, 30000, 0.45, |c, x, z| {
        let bw = c.world.biome_weights(x, z);
        if bw[1] < 0.55 || !c.free(x, z, 8.0) || c.world.normal_at(x, z).0[1] < 0.88 {
            return None;
        }
        if c.rnd.next() > 0.25 + lush(x, z) * 0.6 {
            return None;
        }
        Some(Item { x, z, y: c.world.height_at(x, z) - 0.15, s: 0.75 + c.rnd.next() * 0.6, rot: c.rnd.next() * SIX28, ..Item::default() })
    });
    let mut cacti = cx.pick(trees_q * 0.25, 30000, 0.45, |c, x, z| {
        let bw = c.world.biome_weights(x, z);
        if bw[2] < 0.6 || !c.free(x, z, 7.0) || c.world.normal_at(x, z).0[1] < 0.9 || c.rnd.next() > 0.5 {
            return None;
        }
        Some(Item { x, z, y: c.world.height_at(x, z) - 0.1, s: 0.8 + c.rnd.next() * 0.6, rot: c.rnd.next() * SIX28, ..Item::default() })
    });
    let mut rocks = cx.pick(trees_q * 0.4, 40000, 0.45, |c, x, z| {
        let mut s = 0.4 + c.rnd.next().powf(2.2) * 1.8; // mostly small
        let gy = c.world.height_at(x, z);
        // on a crest a big rock stands against the sky: keep it small
        let ring = |r: f64| {
            gy - (c.world.height_at(x + r, z) + c.world.height_at(x - r, z) + c.world.height_at(x, z + r) + c.world.height_at(x, z - r)) / 4.0
        };
        if ring(6.0) > 0.6 || ring(14.0) > 1.2 {
            s = s.min(0.8);
        }
        if !c.free(x, z, 7.5 + s * 1.2) {
            return None;
        }
        let n = c.world.normal_at(x, z).0;
        if n[1] < 0.8 || (s > 1.2 && n[1] < 0.88) || c.drop_around(x, z, s) > 0.25 + s * 0.3 {
            return None;
        }
        let bw = c.world.biome_weights(x, z);
        let mx = bw[0].max(bw[1]).max(bw[2]);
        let biome = bw.iter().position(|&v| v == mx).unwrap_or(0);
        Some(Item { x, z, y: gy, sink: 0.3, s, rot: c.rnd.next() * SIX28, biome, slope: (1.0 - n[1] * n[1]).sqrt() / n[1], ..Item::default() })
    });
    let mut bushes = cx.pick(trees_q * 0.5, 30000, 0.45, |c, x, z| {
        if !c.free(x, z, 6.0) {
            return None;
        }
        let bw = c.world.biome_weights(x, z);
        if bw[0] > 0.5 {
            return None;
        }
        Some(Item {
            x,
            z,
            y: c.world.height_at(x, z) - 0.03,
            s: 0.5 + c.rnd.next() * 0.7,
            rot: c.rnd.next() * SIX28,
            hue: c.rnd.next(),
            dry: bw[2] > bw[1],
            ..Item::default()
        })
    });
    // the formations of the canyons: big sandstone outcrops away from the roads
    let mesas = cx.pick((trees_q * 0.05).round(), 20000, 0.3, |c, x, z| {
        let bw = c.world.biome_weights(x, z);
        let tw = 4.0 + c.rnd.next() * c.rnd.next() * 7.0;
        if bw[2] < 0.7 || !c.free(x, z, 16.0 + tw) {
            return None;
        }
        let n = c.world.normal_at(x, z).0;
        if n[1] < 0.85 || c.drop_around(x, z, tw * 0.5) > 0.35 + tw * 0.1 {
            return None;
        }
        Some(Item {
            x,
            z,
            y: c.world.height_at(x, z) - tw * 0.06,
            tw,
            rot: c.rnd.next() * SIX28,
            slope: (1.0 - n[1] * n[1]).max(0.0).sqrt() / n[1],
            ..Item::default()
        })
    });

    for it in &mut pines_snow {
        it.th = 7.5 * it.s;
    }
    for it in &mut pines_green {
        it.th = 7.0 * it.s;
    }
    for it in &mut trees {
        it.th = 6.2 * it.s;
    }
    for it in &mut cacti {
        it.th = 3.0 * it.s;
        it.thick = 1.4;
    }
    for it in &mut bushes {
        it.tw = (if it.dry { 1.7 } else { 2.0 }) * it.s;
        it.squash = 0.8;
    }
    for it in &mut rocks {
        it.tw = 2.0 * it.s;
        it.squash = 0.6 + cx.rnd.next() * 0.4;
        it.tilt = 0.0;
    }

    let mut groups: Vec<Group> = Vec::new();
    let cast_tree = quality.tree_shadows;
    let none = |_: &Item| None;
    let pines_snow_s = add_v(&mut groups, GroupKind::FirSnow, variants.pine, &sized(&pines_snow, variants.pine), 1.0, cast_tree, &none);
    let pines_green_s = add_v(&mut groups, GroupKind::FirGreen, variants.pine, &sized(&pines_green, variants.pine), 1.0, cast_tree, &none);
    // canopies a cooler green than the grass, varied per tree
    let tree_col = |it: &Item| Some(hex_linear(TREE_TINT[(h2(it.x, it.z) * 3.0).floor() as usize]));
    let trees_s = add_v(&mut groups, GroupKind::Tree, variants.tree, &sized(&trees, variants.tree), 1.0, cast_tree, &tree_col);
    let cactus_col = |_: &Item| Some(hex_linear(0xc2faff));
    let cacti_s = add_v(&mut groups, GroupKind::Cactus, variants.cactus, &sized(&cacti, variants.cactus), 1.0, true, &cactus_col);
    let ferns: Vec<Item> = bushes.iter().filter(|it| !it.dry).copied().collect();
    let agaves: Vec<Item> = bushes.iter().filter(|it| it.dry).copied().collect();
    add_v(&mut groups, GroupKind::Fern, variants.bush, &sized(&ferns, variants.bush), 0.45, true, &none);
    let agave_col = |it: &Item| Some(hex_linear(if it.hue > 0.5 { 0xcbdbb0 } else { 0xd8d4a8 }));
    add_v(&mut groups, GroupKind::Agave, variants.bush, &sized(&agaves, variants.bush), 0.45, true, &agave_col);
    let rock_col = |it: &Item| Some(hex_linear(ROCK_TINT[it.biome]));
    let rocks_s = add_v(&mut groups, GroupKind::Rock, variants.rock, &sized(&rocks, variants.rock), 0.6, true, &rock_col);
    let mesas_s = add_v(&mut groups, GroupKind::Outcrop, variants.mesa, &sized(&mesas, variants.mesa), 1.0, true, &none);

    // --- grass tufts (green hills, dry canyons), clustered. The two tuft geometries draw from the
    // sequence first: bladeTuft takes 4 rnd() per blade, 6 blades each (its reed branch is off).
    for _ in 0..(6 * 4 * 2) {
        cx.rnd.next();
    }
    let (mut greens, mut drys): (Vec<Item>, Vec<Item>) = (Vec::new(), Vec::new());
    let mut k = 0.0;
    while k < grass_q * 4.0 && ((greens.len() + drys.len()) as f64) < grass_q {
        k += 1.0;
        let (gx, gz) = cx.sample(0.8, 30.0);
        let bw = world.biome_weights(gx, gz);
        if bw[0] > 0.4 || !cx.free(gx, gz, 5.5) {
            continue;
        }
        let to_green = bw[1] > bw[2];
        let n = 3 + (cx.rnd.next() * 8.0).floor() as i32;
        for _ in 0..n {
            let a = cx.rnd.next() * SIX28;
            let d = cx.rnd.next().sqrt() * 2.5;
            let (x, z) = (gx + js_cos(a) * d, gz + js_sin(a) * d);
            if !cx.free(x, z, 5.0) {
                continue;
            }
            let it = Item { x, z, y: world.height_at(x, z) - 0.03, s: 0.8 + cx.rnd.next() * 0.6, rot: cx.rnd.next() * SIX28, ..Item::default() };
            if to_green {
                greens.push(it);
            } else {
                drys.push(it);
            }
        }
    }
    add_plain(&mut groups, GroupKind::GrassGreen, 50.0, 0.45, &greens, &none);
    add_plain(&mut groups, GroupKind::GrassDry, 50.0, 0.45, &drys, &none);

    // --- wild flowers: the geometry draws 5 x (angle, radius, height, head size) first
    for _ in 0..(5 * 4) {
        cx.rnd.next();
    }
    let mut flowers: Vec<Item> = Vec::new();
    let mut k = 0.0;
    while k < grass_q && (flowers.len() as f64) < grass_q * 0.35 {
        k += 1.0;
        let (fx, fz) = cx.sample(0.85, 22.0);
        let bw = world.biome_weights(fx, fz);
        if bw[1] < 0.6 || !cx.free(fx, fz, 5.2) {
            continue;
        }
        let hue = (cx.rnd.next() * PETALS.len() as f64).floor();
        let n = 10 + (cx.rnd.next() * 10.0).floor() as i32;
        for _ in 0..n {
            let a = cx.rnd.next() * SIX28;
            let r = cx.rnd.next().sqrt() * 2.6;
            let (x, z) = (fx + js_cos(a) * r, fz + js_sin(a) * r);
            if !cx.free(x, z, 5.0) {
                continue;
            }
            flowers.push(Item { x, z, y: world.height_at(x, z) - 0.02, s: 0.8 + cx.rnd.next() * 0.5, rot: cx.rnd.next() * SIX28, hue, ..Item::default() });
        }
    }
    let petal = |it: &Item| Some(hex_linear(PETALS[it.hue as usize]));
    add_plain(&mut groups, GroupKind::Flower, 50.0, 0.3, &flowers, &petal);

    // --- roadside markers: reflector posts (asphalt), fence posts (dirt), striped poles (snow)
    let mut posts: [Vec<Item>; 3] = [Vec::new(), Vec::new(), Vec::new()];
    for road in &world.roads {
        for (i, p) in road.pts.iter().enumerate() {
            let step = match p.ty {
                1 => 9,
                2 => 8,
                3 => 6,
                _ => 8,
            };
            if i % step != 0 {
                continue;
            }
            if p.ty == 2 && cx.rnd.next() < 0.35 {
                continue;
            }
            for side in [-1.0_f64, 1.0] {
                let off = (if p.ty == 3 { 5.0 } else { 5.4 }) * side;
                let (x, z) = (p.x - p.tz * off, p.z + p.tx * off);
                if world.road_dist_at(x, z) < 4.9 {
                    continue; // junctions
                }
                let y = world.height_at(x, z) - 0.05;
                let rot = p.tx.atan2(p.tz);
                let tilt = if p.ty == 2 { (cx.rnd.next() - 0.5) * 0.12 } else { 0.0 };
                if (1..=3).contains(&p.ty) {
                    posts[usize::from(p.ty) - 1].push(Item { x, z, y, s: 1.0, rot, tilt, ..Item::default() });
                }
            }
        }
    }
    add_plain(&mut groups, GroupKind::PostReflector, 80.0, 0.45, &posts[0], &none);
    add_plain(&mut groups, GroupKind::PostFence, 80.0, 0.45, &posts[1], &none);
    add_plain(&mut groups, GroupKind::PostSnowPole, 80.0, 0.45, &posts[2], &none);

    // --- obstacles: trees, cacti, big rocks and outcrops
    let ob = |it: &Item, r: f64, y0: f64, y1: f64, kind: ObstacleKind, shape: ObstacleShape| Obstacle {
        x: it.x as f32,
        z: it.z as f32,
        r: r as f32,
        y0: y0 as f32,
        y1: y1 as f32,
        kind,
        shape,
    };
    let (wood, rock, cyl, sph) = (ObstacleKind::Wood, ObstacleKind::Rock, ObstacleShape::Cylinder, ObstacleShape::Sphere);
    let mut obstacles = Vec::new();
    for it in pines_snow_s.iter().chain(&pines_green_s) {
        obstacles.push(ob(it, 0.25_f64.max(0.045 * it.hh), it.y - 1.0, it.y + it.hh * 0.6, wood, cyl));
    }
    for it in &trees_s {
        obstacles.push(ob(it, 0.25_f64.max(0.055 * it.hh), it.y - 1.0, it.y + it.hh * 0.5, wood, cyl));
    }
    for it in &cacti_s {
        // r: arms at bumper height included
        obstacles.push(ob(it, 0.3_f64.max(it.r_low), it.y - 1.0, it.y + it.hh, wood, cyl));
    }
    for it in rocks_s.iter().filter(|it| it.ww > 1.6) {
        obstacles.push(ob(it, it.ww * 0.42, it.y - 2.0, it.y + it.hh * 0.8, rock, sph));
    }
    // outcrops: an upright cylinder (a sphere that big would leave a gap to drive under)
    for it in &mesas_s {
        obstacles.push(ob(it, it.ww * 0.46, it.y - 2.0, it.y + it.hh * 0.9, rock, cyl));
    }

    // --- spots: one example of each model near a road (dev captures look at them up close)
    let near = |list: &[&Item]| -> Option<(f64, f64)> {
        let mut b = *list.first()?;
        for it in list {
            if world.road_dist_at(it.x, it.z) < world.road_dist_at(b.x, b.z) {
                b = it;
            }
        }
        Some((b.x, b.z))
    };
    fn all(l: &[Item]) -> Vec<&Item> {
        l.iter().collect()
    }
    fn biome_of(l: &[Item], b: usize) -> Vec<&Item> {
        l.iter().filter(|it| it.biome == b).collect()
    }
    let lists: [(&'static str, Vec<&Item>); 10] = [
        ("firSnow", all(&pines_snow_s)),
        ("fir", all(&pines_green_s)),
        ("tree", all(&trees_s)),
        ("cactus", all(&cacti_s)),
        ("rock", biome_of(&rocks_s, 2)),
        ("rockHills", biome_of(&rocks_s, 1)),
        ("rockSnow", biome_of(&rocks_s, 0)),
        ("outcrop", all(&mesas_s)),
        ("fern", bushes.iter().filter(|it| !it.dry).collect()),
        ("agave", bushes.iter().filter(|it| it.dry).collect()),
    ];
    let mut spots = Vec::new();
    for (k, list) in &lists {
        if let Some((x, z)) = near(list) {
            spots.push((*k, x, z));
        }
    }
    Scenery { groups, obstacles, spots }
}

// ---------------------------------------------------------------------------------------------
// Physical roadside props (`placeRoadProps`, gfx/objects.js; the bodies live in props.js)

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum PropKind {
    Cone,
    Hay,
    Snowman,
    Barrel,
    Tyres,
}
impl PropKind {
    pub fn name(self) -> &'static str {
        match self {
            PropKind::Cone => "cone",
            PropKind::Hay => "hay",
            PropKind::Snowman => "snowman",
            PropKind::Barrel => "barrel",
            PropKind::Tyres => "tyres",
        }
    }
    /// `PROP_KINDS[kind].half` (props.js).
    pub fn half(self) -> f64 {
        match self {
            PropKind::Cone => 0.36,
            PropKind::Hay => 0.45,
            PropKind::Snowman => 0.85,
            PropKind::Barrel => 0.48,
            PropKind::Tyres => 0.4,
        }
    }
}

/// A roadside prop placement (`props.add(kind, x, z, { yaw })`).
#[derive(Clone, Copy, Debug)]
pub struct RoadProp {
    pub kind: PropKind,
    pub x: f64,
    pub z: f64,
    pub yaw: f64,
}
impl RoadProp {
    /// Initial body height (`heightAt + half + 0.05`, props.js `add`).
    pub fn y(&self, world: &World) -> f64 {
        world.height_at(self.x, self.z) + self.kind.half() + 0.05
    }
}

/// Port of `placeRoadProps`: cones lining asphalt bends, hay bales / tyre stacks on dirt, snowmen /
/// barrels on snow roads (mulberry32(5150)).
pub fn place_road_props(world: &World) -> Vec<RoadProp> {
    let mut rnd = mulberry32(5150);
    let mut out = Vec::new();
    for road in &world.roads {
        let pts = &road.pts;
        let n = pts.len();
        let mut i = 20;
        while i + 20 < n {
            let (a, b) = (&pts[i - 8], &pts[i + 8]);
            let d = b.tx.atan2(b.tz) - a.tx.atan2(a.tz);
            let turn = js_sin(d).atan2(js_cos(d));
            let p = &pts[i];
            // outside of bends gets markers
            if turn.abs() > 0.35 && i % 6 == 0 {
                let side = if turn > 0.0 { 1.0 } else { -1.0 };
                let off = 7.0 + rnd.next() * 0.9; // clear of a car running a little wide
                let (x, z) = (p.x - p.tz * off * side, p.z + p.tx * off * side);
                if world.road_dist_at(x, z) >= 6.2 {
                    let kind = match p.ty {
                        ROAD_TYPE::ASPHALT => PropKind::Cone,
                        ROAD_TYPE::DIRT => {
                            if rnd.next() < 0.7 {
                                PropKind::Hay
                            } else {
                                PropKind::Tyres
                            }
                        }
                        _ => {
                            if rnd.next() < 0.5 {
                                PropKind::Snowman
                            } else {
                                PropKind::Barrel
                            }
                        }
                    };
                    out.push(RoadProp { kind, x, z, yaw: p.tx.atan2(p.tz) });
                }
            }
            i += 2;
        }
    }
    out
}
