//! World generation vs the JS reference (golden data from `golden/dump-world.mjs`) and the
//! assertions of `../hors-piste/test/world.test.mjs` that do not need physics.

use hp_sim::Ground;
use hp_sim::noise::{create_noise_2d, fbm, js_cos, js_sin, mulberry32};
use hp_sim::world::{ROAD_SURF, ROAD_TYPE, World, surf};
use serde_json::Value;
use std::sync::OnceLock;

fn golden(name: &str) -> Value {
    let path = format!("{}/../golden/world/{name}.json", env!("CARGO_MANIFEST_DIR"));
    serde_json::from_str(&std::fs::read_to_string(&path).unwrap_or_else(|e| panic!("{path}: {e}"))).unwrap()
}

fn world11() -> &'static World {
    static W: OnceLock<World> = OnceLock::new();
    W.get_or_init(|| World::new(11))
}

fn f(v: &Value) -> f64 {
    v.as_f64().unwrap()
}
fn fs(v: &Value) -> Vec<f64> {
    v.as_array().unwrap().iter().map(f).collect()
}

/// Worst-difference tracker; prints a summary and asserts the bound.
struct Worst {
    name: &'static str,
    tol: f64,
    worst: f64,
    n: usize,
}
impl Worst {
    fn new(name: &'static str, tol: f64) -> Self {
        Worst { name, tol, worst: 0.0, n: 0 }
    }
    /// `rel`: scale the difference by max(1, |expected|).
    fn check(&mut self, got: f64, want: f64, rel: bool, what: &str) {
        let d = (got - want).abs() / if rel { want.abs().max(1.0) } else { 1.0 };
        assert!(d <= self.tol, "{}: {what}: got {got}, want {want}, diff {d} > {}", self.name, self.tol);
        self.worst = self.worst.max(d);
        self.n += 1;
    }
    fn report(&self) {
        println!("  {:<22} n={:<6} worst diff {:.3e} (tol {:.0e})", self.name, self.n, self.worst, self.tol);
    }
}

#[test]
fn sin_cos_match_v8_bit_for_bit() {
    let g = golden("noise");
    let h = |v: &Value| f64::from_bits(u64::from_str_radix(v.as_str().unwrap(), 16).unwrap());
    for t in g["trig"].as_array().unwrap() {
        let a = h(&t[0]);
        assert_eq!(js_cos(a).to_bits(), h(&t[1]).to_bits(), "cos({a})");
        assert_eq!(js_sin(a).to_bits(), h(&t[2]).to_bits(), "sin({a})");
    }
}

#[test]
fn prng_and_noise_match_js() {
    let g = golden("noise");
    for (key, seed) in [("mulberry", 5u32), ("mulberryBig", 4_000_000_123)] {
        let mut r = mulberry32(seed);
        for (i, want) in fs(&g[key]["values"]).iter().enumerate() {
            assert_eq!(r.next() * 4_294_967_296.0, *want, "{key}[{i}]");
        }
    }
    let mut wn = Worst::new("noise", 1e-12);
    let mut wf = Worst::new("fbm", 1e-12);
    for case in g["noise"].as_array().unwrap() {
        let n = create_noise_2d(case["seed"].as_u64().unwrap() as u32);
        for p in case["pts"].as_array().unwrap() {
            let p = fs(p);
            wn.check(n.noise(p[0], p[1]), p[2], false, "noise");
            wf.check(fbm(&n, p[0] * 0.01, p[1] * 0.01, 4), p[3], false, "fbm");
        }
    }
    wn.report();
    wf.report();
}

/// Compare a strided golden grid (and its full rows) to a Rust grid.
fn check_grid<T: Copy + Into<f64>>(g: &Value, key: &'static str, grid: &[T], v: usize, tol: f64) {
    let mut w = Worst::new(key, tol);
    let gg = &g[key];
    let stride = gg["stride"].as_u64().unwrap() as usize;
    for (n, want) in fs(&gg["values"]).iter().enumerate() {
        w.check(grid[n * stride].into(), *want, true, &format!("k={}", n * stride));
    }
    if let Some(rows) = gg["rows"].as_object() {
        for (j, row) in rows {
            let j: usize = j.parse().unwrap();
            for (i, want) in fs(row).iter().enumerate() {
                w.check(grid[j * v + i].into(), *want, true, &format!("row {j} col {i}"));
            }
        }
    }
    w.report();
}

fn check_world(world: &World, g: &Value, hq: f64) {
    assert_eq!(world.n as u64, g["N"].as_u64().unwrap());
    assert_eq!(world.v as u64, g["V"].as_u64().unwrap());
    assert_eq!(world.cell, f(&g["cell"]));
    assert_eq!(world.half, f(&g["half"]));
    let v = world.v;
    // f32 grids: 1e-4 relative; integer grids exactly
    check_grid(g, "heights", &world.heights, v, 1e-4);
    check_grid(g, "roadDist", &world.road_dist, v, 1e-4);
    check_grid(g, "bsnow", &world.bsnow, v, 1e-4);
    check_grid(g, "basph", &world.basph, v, 1e-4);
    check_grid(g, "bdirt", &world.bdirt, v, 1e-4);
    check_grid(g, "roadType", &world.road_type, v, 0.0);
    check_grid(g, "biome", &world.biome, v, 0.0);
    check_grid(g, "ground", &world.ground, v, 0.0);
    check_grid(g, "roadIdx", &world.road_idx, v, 0.0);

    // roads
    let groads = g["roads"].as_array().unwrap();
    assert_eq!(world.roads.len(), groads.len());
    assert_eq!(world.loop_idx as u64, g["loop"].as_u64().unwrap());
    let mut wp = Worst::new("road points", 1e-3);
    for (r, gr) in world.roads.iter().zip(groads) {
        assert_eq!(r.name, gr["name"].as_str().unwrap());
        assert_eq!(r.closed, gr["closed"].as_bool().unwrap());
        assert_eq!(r.pts.len() as u64, gr["count"].as_u64().unwrap(), "{} point count", r.name);
        assert_eq!(r.length, f(&gr["length"]));
        for p in gr["pts"].as_array().unwrap() {
            let a = fs(p);
            let q = &r.pts[a[0] as usize];
            assert_eq!(q.ty as f64, a[4], "{} pt {} type", r.name, a[0]);
            for (got, want, what) in [(q.x, a[1], "x"), (q.z, a[2], "z"), (q.y, a[3], "y"), (q.tx, a[5], "tx"), (q.tz, a[6], "tz"), (q.s, a[7], "s")] {
                wp.check(got, want, false, &format!("{} pt {} {what}", r.name, a[0]));
            }
        }
    }
    wp.report();

    // lake and spawn
    match (&world.lake, &g["lake"]) {
        (None, Value::Null) => {}
        (Some(l), gl) => {
            for (got, key) in [(l.x, "x"), (l.z, "z"), (l.r, "r"), (l.y, "y")] {
                assert!((got - f(&gl[key])).abs() < 1e-3, "lake.{key}: {got} vs {}", f(&gl[key]));
            }
        }
        (l, gl) => panic!("lake mismatch: {l:?} vs {gl}"),
    }
    let sp = &g["spawn"];
    assert_eq!(world.spawn.idx as u64, sp["idx"].as_u64().unwrap(), "spawn index");
    assert!((world.spawn.x - f(&sp["x"])).abs() < 1e-3);
    assert!((world.spawn.z - f(&sp["z"])).abs() < 1e-3);
    assert!((world.spawn.heading - f(&sp["heading"])).abs() < 1e-6);

    // queries
    let mut wh = Worst::new("heightAt", hq);
    let mut wn = Worst::new("normalAt", 1e-5);
    let mut wr = Worst::new("roadDistAt", 1e-4);
    let mut wb = Worst::new("biomeWeights", 1e-9);
    let mut count = 0;
    for q in g["queries"].as_array().unwrap() {
        let p = fs(&q["p"]);
        let (x, z) = (p[0], p[1]);
        let at = format!("({x}, {z})");
        wh.check(world.height_at(x, z), f(&q["h"]), false, &at);
        let (n, h) = world.normal_at(x, z);
        wh.check(h, f(&q["nh"]), false, &at);
        for (a, b) in n.iter().zip(fs(&q["n"])) {
            wn.check(*a, b, false, &at);
        }
        wr.check(world.road_dist_at(x, z), f(&q["rd"]), true, &at);
        assert_eq!(world.surface_at(x, z) as u64, q["s"].as_u64().unwrap(), "surfaceAt {at}");
        assert_eq!(world.biome_at(x, z) as u64, q["b"].as_u64().unwrap(), "biomeAt {at}");
        for (a, b) in world.biome_weights(x, z).iter().zip(fs(&q["bw"])) {
            wb.check(*a, b, false, &at);
        }
        assert_eq!(world.is_on_road(x, z, 0.0), q["on0"].as_bool().unwrap(), "isOnRoad {at}");
        assert_eq!(world.is_on_road(x, z, 2.0), q["on2"].as_bool().unwrap(), "isOnRoad+2 {at}");
        count += 1;
    }
    for w in [&wh, &wn, &wr, &wb] {
        w.report();
    }
    println!("  {count} query points: surface/biome/isOnRoad exact");
}

#[test]
fn seed11_matches_js() {
    check_world(world11(), &golden("seed11"), 1e-3);
}

#[test]
fn seed3_matches_js() {
    check_world(&World::new(3), &golden("seed3"), 1e-3);
}

#[test]
fn ground_trait_matches_inherent() {
    let w = world11();
    let g: &dyn Ground = w;
    for (x, z) in [(0.0f32, 0.0f32), (123.4, -222.2), (-480.0, 470.0)] {
        assert!((f64::from(g.height_at(x, z)) - w.height_at(f64::from(x), f64::from(z))).abs() < 1e-3);
        let (n, h) = g.normal_at(x, z);
        assert!((h - g.height_at(x, z)).abs() < 1e-4);
        assert!((n.iter().map(|c| c * c).sum::<f32>() - 1.0).abs() < 1e-5);
        assert_eq!(g.surface_at(x, z), w.surface_at(f64::from(x), f64::from(z)));
    }
}

// ---- ports of test/world.test.mjs (the non-physics assertions) ----

#[test]
fn roads_grade_limited_and_surface_grid_marks_them() {
    let w = world11();
    for r in &w.roads {
        let max_grade = r.pts.windows(2).map(|p| (p[1].y - p[0].y).abs() / 2.0).fold(0.0, f64::max);
        let on_road = r.pts.iter().filter(|p| w.is_on_road(p.x, p.z, 0.0)).count() as f64 / r.pts.len() as f64;
        println!("  {}: {:.2} km, max grade {:.1}%, centreline on road {:.1}%", r.name, r.length / 1000.0, max_grade * 100.0, on_road * 100.0);
        assert!(max_grade < 0.13 && on_road > 0.99, "{}: grade {max_grade}, on road {on_road}", r.name);
    }
}

#[test]
fn height_at_matches_the_render_mesh() {
    // JS cross-checks cannon's heightfield raycast against heightAt; here: heightAt reproduces the
    // grid at nodes and is continuous across the triangle diagonal.
    let w = world11();
    for &(i, j) in &[(0usize, 0usize), (200, 200), (399, 10), (10, 399), (133, 77)] {
        let (x, z) = (-w.half + i as f64 * w.cell, -w.half + j as f64 * w.cell);
        assert!((w.height_at(x, z) - f64::from(w.heights[j * w.v + i])).abs() < 1e-6);
    }
    let (x, z) = (-w.half + 100.0 * w.cell, -w.half + 50.0 * w.cell);
    for t in [0.2, 0.5, 0.8] {
        let e = 1e-7;
        let a = w.height_at(x + t * w.cell + e, z + t * w.cell);
        let b = w.height_at(x + t * w.cell - e, z + t * w.cell);
        assert!((a - b).abs() < 1e-4);
    }
}

#[test]
fn spawn_is_on_the_loop_and_constants_are_sane() {
    let w = world11();
    let sp = w.spawn;
    let p = &w.loop_road().pts[sp.idx];
    assert_eq!((p.x, p.z), (sp.x, sp.z));
    assert!((sp.heading - p.tx.atan2(p.tz)).abs() < 1e-12);
    assert!(w.is_on_road(sp.x, sp.z, 0.0));
    assert_eq!(w.roads.len(), 3);
    assert!(w.roads[0].closed && !w.roads[1].closed && !w.roads[2].closed);
    assert_eq!(ROAD_SURF[ROAD_TYPE::ASPHALT as usize], surf::ASPHALT);
    assert_eq!(ROAD_SURF[ROAD_TYPE::SNOW as usize], surf::SNOWROAD);
    assert!(w.lake.is_some());
}

#[test]
fn generation_time() {
    let t = std::time::Instant::now();
    let w = World::new(11);
    println!("  World::new(11): {:?} (debug builds are much slower; use --release)", t.elapsed());
    assert_eq!(w.v, 401);
}
