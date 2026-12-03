//! Scenery placement vs the JS reference (golden data from `golden/dump-scenery.mjs`): instance
//! counts, chunk buckets, instance matrices and colours, obstacles, spots and roadside props.

use hp_sim::physics::{ObstacleKind, ObstacleShape};
use hp_sim::scenery::{GroupKind, Quality, VariantTable, place_road_props, place_scenery};
use hp_sim::world::World;
use serde_json::Value;
use std::collections::HashMap;
use std::time::Instant;

const TOL: f64 = 1e-4;

fn golden(name: &str) -> Value {
    let path = format!("{}/../golden/scenery/{name}.json", env!("CARGO_MANIFEST_DIR"));
    serde_json::from_str(&std::fs::read_to_string(&path).unwrap_or_else(|e| panic!("{path}: {e}"))).unwrap()
}
fn f(v: &Value) -> f64 {
    v.as_f64().unwrap()
}

#[derive(Default)]
struct Worst(HashMap<&'static str, (f64, usize)>);
impl Worst {
    fn check(&mut self, what: &'static str, got: f64, want: f64, ctx: &dyn Fn() -> String) {
        let d = (got - want).abs();
        assert!(d <= TOL, "{what}: got {got}, want {want}, diff {d:e} > {TOL:e} ({})", ctx());
        let e = self.0.entry(what).or_insert((0.0, 0));
        e.0 = e.0.max(d);
        e.1 += 1;
    }
    fn report(&self, tier: &str) {
        let mut v: Vec<_> = self.0.iter().collect();
        v.sort_by_key(|(k, _)| **k);
        for (k, (w, n)) in v {
            println!("  [{tier}] {k:<12} n={n:<6} worst diff {w:.3e}");
        }
    }
}

fn run_tier(tier: &str, quality: Quality) {
    let g = golden(tier);
    let seed = g["seed"].as_u64().unwrap() as u32;
    assert_eq!(f(&g["quality"]["trees"]) as u32, quality.trees);
    assert_eq!(f(&g["quality"]["grass"]) as u32, quality.grass);
    let world = World::new(seed);
    let t0 = Instant::now();
    let sc = place_scenery(&world, &quality, &VariantTable::BUILTIN);
    let dt = t0.elapsed();
    println!("  [{tier}] place_scenery {:.1} ms", dt.as_secs_f64() * 1e3);
    let mut w = Worst::default();

    // ---- groups
    let jg = g["groups"].as_array().unwrap();
    assert_eq!(sc.groups.len(), jg.len(), "group count: rust {:?}", sc.groups.iter().map(|g| (g.kind.name(), g.variant, g.instances.len())).collect::<Vec<_>>());
    for gj in jg {
        let (name, variant) = (gj["name"].as_str().unwrap(), gj["variant"].as_str().unwrap());
        let grp = sc.groups.iter().find(|x| x.kind.name() == name && x.variant == variant).unwrap_or_else(|| panic!("group {name}/{variant} missing"));
        let label = format!("{tier} {name}/{variant}");
        assert_eq!(grp.instances.len(), gj["count"].as_u64().unwrap() as usize, "{label}: count");
        assert_eq!(grp.reach, f(&gj["reach"]) as f32, "{label}: reach");
        assert_eq!(grp.cast, gj["cast"].as_bool().unwrap(), "{label}: cast");
        // chunk buckets: one JS InstancedMesh per chunk, in first-appearance order
        let buckets = grp.buckets();
        let counts: Vec<u64> = buckets.iter().map(|b| b.1.len() as u64).collect();
        let want: Vec<u64> = gj["meshCounts"].as_array().unwrap().iter().map(|v| v.as_u64().unwrap()).collect();
        assert_eq!(counts, want, "{label}: chunk bucket sizes");
        let order: Vec<usize> = buckets.iter().flat_map(|b| b.1.iter().copied()).collect();
        for (n, (i, (m, c))) in gj["idx"].as_array().unwrap().iter().zip(gj["m"].as_array().unwrap().iter().zip(gj["c"].as_array().unwrap())).enumerate() {
            let i = i.as_u64().unwrap() as usize;
            let it = &grp.instances[order[i]];
            let mat = it.matrix();
            let ctx = || format!("{label} #{i} (sample {n})");
            for (e, v) in m.as_array().unwrap().iter().enumerate() {
                let name = match e { 12..=14 => "position", 0 | 5 | 10 => "matrix diag", _ => "matrix rot" };
                w.check(name, f64::from(mat[e]), f(v), &ctx);
            }
            match (it.color, c.as_array()) {
                (None, None) => {}
                (Some(col), Some(wc)) => {
                    for k in 0..3 {
                        w.check("colour", f64::from(col[k]), f(&wc[k]), &ctx);
                    }
                }
                (a, b) => panic!("{}: colour presence: rust {a:?}, js {b:?}", ctx()),
            }
        }
    }

    // ---- obstacles, exact order
    let jo = g["obstacles"].as_array().unwrap();
    assert_eq!(sc.obstacles.len(), jo.len(), "{tier}: obstacle count");
    for (i, (o, j)) in sc.obstacles.iter().zip(jo).enumerate() {
        let ctx = || format!("{tier} obstacle #{i}");
        w.check("obstacle x", f64::from(o.x), f(&j[0]), &ctx);
        w.check("obstacle z", f64::from(o.z), f(&j[1]), &ctx);
        w.check("obstacle r", f64::from(o.r), f(&j[2]), &ctx);
        w.check("obstacle y0", f64::from(o.y0), f(&j[3]), &ctx);
        w.check("obstacle y1", f64::from(o.y1), f(&j[4]), &ctx);
        let kind = if j[5] == "wood" { ObstacleKind::Wood } else { ObstacleKind::Rock };
        let shape = if j[6] == "sphere" { ObstacleShape::Sphere } else { ObstacleShape::Cylinder };
        assert_eq!((o.kind, o.shape), (kind, shape), "{}: kind/shape", ctx());
    }

    // ---- spots
    let js = g["spots"].as_object().unwrap();
    assert_eq!(sc.spots.len(), js.len(), "{tier}: spots {:?}", sc.spots);
    for (k, v) in js {
        let (x, z) = sc.spot(k).unwrap_or_else(|| panic!("{tier}: spot {k} missing"));
        let ctx = || format!("{tier} spot {k}");
        w.check("spot", x, f(&v["x"]), &ctx);
        w.check("spot", z, f(&v["z"]), &ctx);
    }

    let keys: Vec<&str> = g["spotKeys"].as_array().unwrap().iter().map(|v| v.as_str().unwrap()).collect();
    assert_eq!(sc.spots.iter().map(|s| s.0).collect::<Vec<_>>(), keys, "{tier}: spot key order");

    // ---- roadside props
    let props = place_road_props(&world);
    let jp = g["roadProps"].as_array().unwrap();
    assert_eq!(props.len(), jp.len(), "{tier}: road prop count");
    for (i, (p, j)) in props.iter().zip(jp).enumerate() {
        assert_eq!(p.kind.name(), j[0].as_str().unwrap(), "{tier} prop #{i} kind");
        let ctx = || format!("{tier} prop #{i}");
        w.check("prop x", p.x, f(&j[1]), &ctx);
        w.check("prop z", p.z, f(&j[2]), &ctx);
        w.check("prop yaw", p.yaw, f(&j[3]), &ctx);
    }
    println!("  [{tier}] {} groups, {} instances, {} obstacles, {} props", sc.groups.len(), sc.groups.iter().map(|g| g.instances.len()).sum::<usize>(), sc.obstacles.len(), props.len());
    w.report(tier);
}

#[test]
fn high_tier_matches_js() {
    run_tier("high", Quality::HIGH);
}
#[test]
fn medium_tier_matches_js() {
    run_tier("medium", Quality::MEDIUM);
}
#[test]
fn low_tier_matches_js() {
    run_tier("low", Quality::LOW);
}

#[test]
fn variant_table_matches_props_gen() {
    let v = golden("variants");
    let t = VariantTable::BUILTIN;
    for (key, list) in [("PINE", t.pine), ("TREE", t.tree), ("BUSH", t.bush), ("AGAVE", t.bush), ("ROCK", t.rock), ("MESA", t.mesa), ("CACT", t.cactus)] {
        let jl = v[key].as_array().unwrap();
        assert_eq!(list.len(), jl.len(), "{key}");
        for (a, b) in list.iter().zip(jl) {
            assert_eq!(a.name, b["name"].as_str().unwrap());
            // (serde_json parses floats within 1 ulp, so no bit comparison)
            for (got, want) in [(a.h, &b["h"]), (a.w, &b["w"]), (a.r_low, &b["rLow"])] {
                assert!((got - f(want)).abs() < 1e-12, "{key} {}: {got} vs {want}", a.name);
            }
        }
    }
}

#[test]
fn high_tier_is_fast() {
    let world = World::new(11);
    let t0 = Instant::now();
    let sc = place_scenery(&world, &Quality::HIGH, &VariantTable::BUILTIN);
    let ms = t0.elapsed().as_secs_f64() * 1e3;
    println!("high tier placement: {ms:.1} ms ({} obstacles)", sc.obstacles.len());
    assert!(sc.group(GroupKind::Tree, "TreeR1").is_some());
    if !cfg!(debug_assertions) {
        assert!(ms < 300.0, "placement took {ms} ms");
    }
}
