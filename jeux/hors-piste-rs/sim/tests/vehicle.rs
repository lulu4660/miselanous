//! Port of `../hors-piste/test/vehicles.test.mjs` (same scenarios, same pass criteria), the
//! `dev/handling.mjs` bench, and comparisons against the golden numbers dumped from the JS game
//! (`golden/vehicle/*.json`, see `golden/dump-vehicle.mjs`).
//!
//! Run `cargo test -p hp-sim --test vehicle -- --nocapture` (add `--release` for speed) to see the
//! JS-vs-Rust tables the report is made of.
use hp_sim::ground::{Flat, Ground};
use hp_sim::physics::*;
use hp_sim::vehicle::Car;
use hp_sim::vehicles::*;
use serde_json::Value;
use std::f64::consts::PI;
use std::sync::Arc;

// ====================================================================== grounds
/// `flatMap` of test/flatmap.mjs: flat (or sloped along x) ground of one surface.
#[derive(Clone)]
pub struct FlatMap { surf: u8, h: f64, slope: f64, half: f64 }
impl Ground for FlatMap {
    fn height_at(&self, x: f32, _z: f32) -> f32 { (self.h + (x as f64).clamp(-self.half, self.half) * self.slope) as f32 }
    fn normal_at(&self, x: f32, z: f32) -> ([f32; 3], f32) {
        let l = (self.slope * self.slope + 1.0).sqrt();
        ([(-self.slope / l) as f32, (1.0 / l) as f32, 0.0], self.height_at(x, z))
    }
    fn surface_at(&self, _x: f32, _z: f32) -> u8 { self.surf }
}
fn flat_map(surf: u8, h: f64, slope: f64, size: f64, n: usize) -> Physics {
    let half = size / 2.0;
    let cell = size / n as f64;
    let v = n + 1;
    let mut heights = vec![0.0f32; v * v];
    for j in 0..v { for i in 0..v { heights[j * v + i] = (h + (-half + i as f64 * cell) * slope) as f32; } }
    Physics::new(TerrainGrid::new(n, cell, half, heights), Arc::new(FlatMap { surf, h, slope, half }))
}
fn default_map() -> Physics { flat_map(s::ASPHALT, 0.5, 0.0, 600.0, 240) }
fn map_surf(surf: u8, size: f64, n: usize) -> Physics { flat_map(surf, 0.5, 0.0, size, n) }

/// `sampleTri` of world.js on an explicit grid.
pub struct GridGround { pub grid: TerrainGrid, pub surf: u8 }
impl GridGround {
    fn sample(&self, x: f32, z: f32) -> (f32, f32, f32) {
        let (n, cell, half, v) = (self.grid.n, self.grid.cell as f32, self.grid.half as f32, self.grid.v());
        let mut fx = (x + half) / cell; let mut fz = (z + half) / cell;
        let hi = n as f32 - 1e-4;
        fx = fx.clamp(0.0, hi); fz = fz.clamp(0.0, hi);
        let (i, j) = (fx as usize, fz as usize);
        let (u, w) = (fx - i as f32, fz - j as f32);
        let k = j * v + i;
        let hs = &self.grid.heights;
        let (h00, h10, h01, h11) = (hs[k], hs[k + 1], hs[k + v], hs[k + v + 1]);
        if u > w { (h00 + (h10 - h00) * u + (h11 - h10) * w, (h10 - h00) / cell, (h11 - h10) / cell) }
        else { (h00 + (h11 - h01) * u + (h01 - h00) * w, (h11 - h01) / cell, (h01 - h00) / cell) }
    }
}
impl Ground for GridGround {
    fn height_at(&self, x: f32, z: f32) -> f32 { self.sample(x, z).0 }
    fn normal_at(&self, x: f32, z: f32) -> ([f32; 3], f32) {
        let (h, dx, dz) = self.sample(x, z);
        let l = (dx * dx + 1.0 + dz * dz).sqrt();
        ([-dx / l, 1.0 / l, -dz / l], h)
    }
    fn surface_at(&self, _x: f32, _z: f32) -> u8 { self.surf }
}

// ====================================================================== helpers
fn run(phys: &mut Physics, seconds: f64, mut f: impl FnMut(&mut Physics)) {
    let n = seconds / STEP;
    let mut k = 0.0;
    while k < n { f(phys); phys.update(STEP); k += 1.0; }
}
fn wrap(a: f64) -> f64 { a.sin().atan2(a.cos()) }
fn golden(name: &str) -> Value {
    let p = format!("{}/../golden/vehicle/{}", env!("CARGO_MANIFEST_DIR"), name);
    serde_json::from_str(&std::fs::read_to_string(&p).unwrap_or_else(|e| panic!("{p}: {e} (run node golden/dump-vehicle.mjs)"))).unwrap()
}
fn f(v: &Value) -> f64 { v.as_f64().unwrap_or(f64::NAN) }
fn car_of(phys: &mut Physics, spec: &VehicleSpec, player: bool) -> CarId { phys.add_vehicle(spec, player) }
fn speed3(c: &Car) -> f64 { c.vel.length() }

/// Relative/absolute tolerance check with a printed row.
struct Table { rows: Vec<String>, fails: Vec<String> }
impl Table {
    fn new() -> Self { Table { rows: vec![], fails: vec![] } }
    fn cmp(&mut self, what: &str, rust: f64, js: f64, rel: f64, abs: f64) {
        let d = (rust - js).abs();
        let ok = d <= abs.max(rel * js.abs());
        self.rows.push(format!("{what:<46} js {js:>10.3}  rust {rust:>10.3}  d {:>+7.1}%{}", if js.abs() > 1e-9 { 100.0 * (rust - js) / js.abs() } else { 0.0 }, if ok { "" } else { "   <-- OUT" }));
        if !ok { self.fails.push(format!("{what}: rust {rust:.4} vs js {js:.4} (tol {rel} rel / {abs} abs)")); }
    }
    fn finish(self, title: &str) {
        eprintln!("--- {title}");
        for r in &self.rows { eprintln!("  {r}"); }
        assert!(self.fails.is_empty(), "{title}: out of tolerance:\n{}", self.fails.join("\n"));
    }
}

// ====================================================================== scenarios (vehicles.test.mjs)
struct Settle { grounded: usize, compression: [f64; 4], speed: f64, y: f64 }
fn sc_settle(spec: &VehicleSpec) -> Settle {
    let mut p = default_map();
    let id = car_of(&mut p, spec, true);
    p.reset_car(id, 0.0, 0.0, 0.0);
    run(&mut p, 4.0, |_| {});
    let c = p.car(id);
    Settle { grounded: c.grounded_count, compression: std::array::from_fn(|i| c.wheels[i].compression), speed: speed3(c), y: c.pos.y }
}

fn sc_slope(spec: &VehicleSpec) -> f64 {
    let mut p = flat_map(s::ASPHALT, 5.0, (12.0f64 * PI / 180.0).tan(), 600.0, 240);
    let id = car_of(&mut p, spec, false);
    p.reset_car(id, 0.0, 0.0, PI / 2.0);
    run(&mut p, 3.0, |_| {});
    let x0 = p.car(id).pos.x;
    run(&mut p, 4.0, |_| {});
    p.car(id).pos.x - x0
}

#[derive(Default, Debug, Clone)]
struct Top { vtop: f64, min_up: f64, airborne: u32, t25: f64, t100kmh: f64, t50kmh: f64, t100m: f64, brake_dist: f64, brake_time: f64 }
fn sc_top(spec: &VehicleSpec, surf: u8) -> Top {
    let mut p = map_surf(surf, 2400.0, 300);
    let id = car_of(&mut p, spec, false);
    p.reset_car(id, 0.0, -1100.0, 0.0);
    p.car_mut(id).input.throttle = 1.0;
    let (mut min_up, mut airborne, mut tt, mut t) = (1.0f64, 0u32, 0.0, 0.0);
    let (mut t25, mut t27, mut t50, mut d100) = (f64::NAN, f64::NAN, f64::NAN, f64::NAN);
    let z0 = p.car(id).pos.z;
    run(&mut p, 32.0, |p| {
        tt += STEP; t += STEP;
        let c = p.car(id);
        if tt > 1.0 { min_up = min_up.min(c.r[4]); if c.grounded_count < 2 { airborne += 1; } }
        if t25.is_nan() && c.forward_speed >= 25.0 { t25 = t; }
        if t27.is_nan() && c.forward_speed >= 100.0 / 3.6 { t27 = t; }
        if t50.is_nan() && c.forward_speed >= 50.0 / 3.6 { t50 = t; }
        if d100.is_nan() && c.pos.z - z0 >= 100.0 { d100 = t; }
    });
    let vtop = p.car(id).forward_speed;
    p.reset_car(id, 0.0, -1100.0, 0.0);
    p.car_mut(id).input.throttle = 1.0;
    run(&mut p, 0.5, |_| {});
    while p.car(id).forward_speed < 25.0 { p.update(STEP); }
    let zb = p.car(id).pos.z;
    p.car_mut(id).input.throttle = -1.0;
    let mut tb = 0.0;
    while p.car(id).forward_speed > 0.5 { p.update(STEP); tb += STEP; }
    Top { vtop, min_up, airborne, t25, t100kmh: t27, t50kmh: t50, t100m: d100, brake_dist: p.car(id).pos.z - zb, brake_time: tb }
}

struct Recover { yaw_drift: f64, up: f64 }
fn sc_recover(spec: &VehicleSpec) -> Recover {
    let mut p = map_surf(s::ASPHALT, 600.0, 240);
    let id = car_of(&mut p, spec, false);
    p.reset_car(id, 0.0, -150.0, 0.0);
    p.car_mut(id).input.throttle = 0.6;
    run(&mut p, 2.5, |_| {});
    p.car_mut(id).input.steer = -1.0; run(&mut p, 1.5, |_| {});
    p.car_mut(id).input.steer = 0.0; run(&mut p, 2.0, |_| {});
    let y0 = p.car(id).heading_yaw(); run(&mut p, 1.0, |_| {});
    Recover { yaw_drift: wrap(p.car(id).heading_yaw() - y0), up: p.car(id).r[4] }
}

fn sc_drive_off(spec: &VehicleSpec) -> f64 {
    let mut p = map_surf(s::ASPHALT, 600.0, 240);
    let id = car_of(&mut p, spec, true);
    p.reset_car(id, 0.0, 0.0, 0.0);
    run(&mut p, 2.0, |p| { let i = &mut p.car_mut(id).input; i.throttle = 0.0; i.brake = 0.12; });
    p.car_mut(id).vel.z -= 0.01; // settle with a tiny backwards creep, as on the real map
    run(&mut p, 2.0, |p| { let i = &mut p.car_mut(id).input; i.throttle = 1.0; i.brake = 0.0; });
    p.car(id).forward_speed
}

#[derive(Debug, Clone, Default)]
struct Corner { vm: f64, r: f64, lat_g: f64, mu: f64, max_beta: f64, up: f64 }
fn sc_corner(spec: &VehicleSpec, surf: u8) -> Corner {
    let mut p = map_surf(surf, 1400.0, 140);
    let id = car_of(&mut p, spec, true);
    p.car_mut(id).assist = 1.0;
    p.reset_car(id, -550.0, -550.0, PI / 4.0);
    run(&mut p, 10.0, |p| { let c = p.car_mut(id); c.input.throttle = if c.forward_speed < 20.0 { 1.0 } else { 0.4 }; c.input.steer = 0.0; });
    let (mut max_beta, mut v, mut n, mut turned, mut prev) = (0.0f64, 0.0, 0.0, 0.0, None::<f64>);
    let mut k = 0.0;
    while k < 3.0 / STEP {
        { let c = p.car_mut(id); c.input.throttle = if c.forward_speed < 18.0 { 1.0 } else { 0.4 }; c.input.steer = 1.0; }
        p.update(STEP);
        let c = p.car(id);
        max_beta = max_beta.max(c.beta.abs());
        let h = c.vel.x.atan2(c.vel.z);
        if k * STEP > 1.5 {
            if let Some(pv) = prev { turned += wrap(h - pv).abs(); }
            v += c.vel.x.hypot(c.vel.z); n += 1.0;
        }
        prev = Some(h);
        k += 1.0;
    }
    let vm = v / n;
    let r = (vm * n * STEP) / turned.max(1e-6);
    let mu = SURF_GRIP[surf as usize] * spec.grip[surf as usize];
    Corner { vm, r, lat_g: vm * vm / r / 9.81, mu, max_beta, up: p.car(id).r[4] }
}

fn sc_roof(spec: &VehicleSpec) -> f64 {
    let mut p = default_map();
    let id = car_of(&mut p, spec, false);
    p.reset_car(id, 0.0, 0.0, 0.0);
    { let c = p.car_mut(id); let pos = c.pos + glam::DVec3::Y; c.set_pose(pos, glam::DQuat::from_xyzw(0.0, 0.0, 1.0, 0.0)); }
    let (mut t, mut up) = (0.0, -1.0);
    run(&mut p, 7.0, |p| { t += STEP; if up < 0.0 && p.car(id).r[4] > 0.9 && t > 1.0 { up = t; } });
    up
}

struct CarCar { max_rise: f64, min_up: f64, finite: bool, events: usize }
fn sc_car_car() -> CarCar {
    let mut p = map_surf(s::ASPHALT, 600.0, 240);
    let a = p.add_vehicle(&MISTRAL, false);
    let b = p.add_vehicle(&BISON, false);
    let c = p.add_vehicle(&CRIQUET, false);
    p.reset_car(a, 0.0, -30.0, 0.0); p.reset_car(b, 0.4, 30.0, PI); p.reset_car(c, -30.0, 0.0, PI / 2.0);
    run(&mut p, 1.0, |_| {});
    for k in [a, b, c] { p.car_mut(k).input.throttle = 1.0; }
    let (mut max_y, mut min_up, mut events) = (0.0f64, 1.0f64, 0usize);
    run(&mut p, 6.0, |p| {
        for k in [a, b, c] { let c = p.car(k); max_y = max_y.max(c.pos.y - (0.5 - c.spec.box_.min_y + 0.35)); min_up = min_up.min(c.r[4]); }
        events += p.drain_events().iter().filter(|e| matches!(e, PhysEvent::CarCar { .. })).count();
    });
    let finite = [a, b, c].iter().all(|k| { let c = p.car(*k); (c.pos.x + c.pos.y + c.pos.z).is_finite() });
    CarCar { max_rise: max_y, min_up, finite, events }
}

// ====================================================================== pass criteria (as in the JS tests)
#[test]
fn settles_on_flat_ground_wheels_in_travel_at_rest() {
    for spec in &VEHICLES {
        let r = sc_settle(spec);
        assert_eq!(r.grounded, 4, "{}", spec.name);
        for c in r.compression { assert!(c > 0.03 && c < spec.rest_length * 0.85, "{}: compression {c:.3}", spec.name); }
        assert!(r.speed < 0.03, "{}: not at rest ({})", spec.name, r.speed);
    }
}

#[test]
fn holds_a_12_degree_asphalt_slope_without_throttle() {
    for spec in &VEHICLES {
        let creep = sc_slope(spec);
        assert!(creep.abs() < 0.3, "{}: creep {creep:.2}", spec.name);
    }
}

#[test]
fn top_speed_stable_and_grounded_braking_asphalt_dirt_snow() {
    for spec in &VEHICLES {
        let mut d = vec![];
        for (name, surf) in [("asphalt", s::ASPHALT), ("dirt", s::DIRT), ("snow road", s::SNOWROAD)] {
            let t = sc_top(spec, surf);
            assert!(t.vtop > spec.top_speed * 0.85 && t.vtop < spec.top_speed * 1.08, "{} {name}: top {:.1} vs {}", spec.name, t.vtop, spec.top_speed);
            assert!(t.min_up > 0.95 && t.airborne < 10, "{} {name}: stable at speed (up {:.3}, airborne steps {})", spec.name, t.min_up, t.airborne);
            d.push(t.brake_dist);
        }
        eprintln!("  {}: braking 25->0 m/s  asphalt {:.1} m, dirt {:.1} m, snow {:.1} m", spec.name, d[0], d[1], d[2]);
        assert!(d[0] < d[1] && d[1] < d[2], "{}: {d:?}", spec.name);
    }
}

#[test]
fn centred_steering_goes_straight_after_a_full_lock_turn() {
    for spec in &VEHICLES {
        let r = sc_recover(spec);
        assert!(r.yaw_drift.abs() < 0.04 && r.up > 0.9, "{}: drift {} up {}", spec.name, r.yaw_drift, r.up);
    }
}

#[test]
fn drives_off_after_settling() {
    for spec in &VEHICLES {
        let v = sc_drive_off(spec);
        assert!(v > 6.0, "{}: speed after 2 s: {v:.2}", spec.name);
    }
}

#[test]
fn full_lock_corners_at_the_tyres_grip_without_spinning() {
    for spec in &VEHICLES {
        for surf in [s::ASPHALT, s::DIRT, s::SNOWROAD] {
            let c = sc_corner(spec, surf);
            assert!(c.lat_g > 0.75 * c.mu && c.max_beta < 0.8 && c.up > 0.8,
                "{} surface {surf}: R {:.0} m at {:.1} m/s = {:.2} g for mu {:.2}, max slip {:.0} deg", spec.name, c.r, c.vm, c.lat_g, c.mu, c.max_beta * 57.3);
        }
    }
}

#[test]
fn rights_itself_from_the_roof() {
    for spec in &VEHICLES {
        let up = sc_roof(spec);
        assert!(up > 0.0 && up < 6.5, "{}: upright after {up}", spec.name);
    }
}

#[test]
fn car_to_car_impacts_no_ride_ups_no_flips_no_nan() {
    let r = sc_car_car();
    eprintln!("  max rise {:.2} m, min up {:.2}, carCar events {}", r.max_rise, r.min_up, r.events);
    assert!(r.finite);
    assert!(r.max_rise < 0.9, "no ride-up: {}", r.max_rise);
    assert!(r.events > 0, "the collisions raise carCar events");
}

// ====================================================================== heightfield
#[test]
fn heightfield_matches_ground_triangulation() {
    let (n, size) = (40usize, 400.0f64);
    let cell = size / n as f64;
    let v = n + 1;
    let mut heights = vec![0.0f32; v * v];
    for j in 0..v { for i in 0..v {
        heights[j * v + i] = ((i * 7 + j * 13) % 11) as f32 * 0.7 + (i as f32 * 0.31).sin() * 3.0 + j as f32 * 0.2;
    } }
    let g = GridGround { grid: TerrainGrid::new(n, cell, size / 2.0, heights), surf: 1 };
    let phys = Physics::new(g.grid.clone(), Arc::new(GridGround { grid: g.grid.clone(), surf: 1 }));
    let mut worst = 0.0f64;
    for k in 0..400 {
        let x = -190.0 + (k as f64 * 37.13) % 380.0;
        let z = -190.0 + (k as f64 * 53.71) % 380.0;
        let hr = phys.terrain_height_ray(x, z).expect("ray hits the terrain right after new()");
        worst = worst.max((hr - g.height_at(x as f32, z as f32) as f64).abs());
    }
    assert!(worst < 2e-3, "heightfield vs height_at: worst {worst}");
}

#[test]
fn flat_ground_type_is_usable() {
    // the `Flat` ground of ground.rs works too
    let g = Flat(1);
    let mut phys = Physics::new(TerrainGrid::from_ground(&g, 100, 400.0), Arc::new(Flat(1)));
    let id = phys.add_vehicle(&CABRI, true);
    phys.reset_car(id, 0.0, 0.0, 0.0);
    run(&mut phys, 3.0, |_| {});
    assert_eq!(phys.car(id).grounded_count, 4);
}

// ====================================================================== golden: per-step traces
/// Per-step state of one scenario to compare with traces.json: [step, p(3), v(3), w(3), q(4), suspLen(4), suspForce(4)].
fn trace_rust(spec: &VehicleSpec, kind: &str) -> Vec<Vec<f64>> {
    let mut p = map_surf(s::ASPHALT, 600.0, 240);
    let id = car_of(&mut p, spec, true);
    p.reset_car(id, 0.0, if kind == "settle" { 0.0 } else { -100.0 }, 0.0);
    let mut rows = vec![];
    for k in 0..150 {
        if kind == "launch" { p.car_mut(id).input.throttle = 1.0; }
        if kind == "steer" { let i = &mut p.car_mut(id).input; i.throttle = 1.0; i.steer = if k > 60 { 1.0 } else { 0.0 }; }
        p.update(STEP);
        let c = p.car(id);
        let mut r = vec![(k + 1) as f64, c.pos.x, c.pos.y, c.pos.z, c.vel.x, c.vel.y, c.vel.z, c.ang_vel.x, c.ang_vel.y, c.ang_vel.z, c.q.x, c.q.y, c.q.z, c.q.w];
        r.extend(c.wheels.iter().map(|w| w.suspension_length));
        r.extend(c.wheels.iter().map(|w| w.suspension_force));
        rows.push(r);
    }
    rows
}

#[test]
fn golden_chassis_inertia_and_mass_match() {
    let g = golden("tests.json");
    for spec in &VEHICLES {
        let m = &g["meta"][spec.id];
        let i = hp_sim::vehicle::chassis_inertia(spec);
        for (k, v) in [i.x, i.y, i.z].iter().enumerate() {
            let js = f(&m["inertia"][k]);
            assert!((v - js).abs() < 1e-6 * js, "{} inertia[{k}] {v} vs {js}", spec.id);
        }
        assert_eq!(f(&m["mass"]), spec.mass);
    }
}

#[test]
fn golden_step_traces() {
    let g = golden("traces.json");
    let mut t = Table::new();
    for spec in &VEHICLES {
        for kind in ["settle", "launch", "steer"] {
            let js = g[spec.id][kind]["rows"].as_array().unwrap();
            let rs = trace_rust(spec, kind);
            // largest deviations over the trace
            let (mut dp, mut dv, mut dl, mut df) = (0.0f64, 0.0f64, 0.0f64, 0.0f64);
            for (a, b) in rs.iter().zip(js) {
                for k in 1..4 { dp = dp.max((a[k] - f(&b[k])).abs()); }
                for k in 4..7 { dv = dv.max((a[k] - f(&b[k])).abs()); }
                for k in 14..18 { dl = dl.max((a[k] - f(&b[k])).abs()); }
                for k in 18..22 { df = df.max((a[k] - f(&b[k])).abs() / spec.mass); }
            }
            let last = rs.last().unwrap();
            let jl = js.last().unwrap();
            t.rows.push(format!("{:<8} {:<7} max |dpos| {dp:.4} m  |dvel| {dv:.4} m/s  |dsuspLen| {dl:.4} m  |dForce| {df:.2} m/s2   end z {:.3} (js {:.3}) y {:.4} (js {:.4})",
                spec.id, kind, last[3], f(&jl[3]), last[2], f(&jl[2])));
            // the model is the same equations in f64/f32 around a different contact solver:
            // the traces have to stay close, not equal
            let (pt, vt) = if kind == "settle" { (0.01, 0.05) } else if kind == "launch" { (0.25, 0.25) } else { (0.6, 0.6) };
            if dp > pt || dv > vt { t.fails.push(format!("{} {kind}: dpos {dp:.4} dvel {dv:.4}", spec.id)); }
        }
    }
    t.finish("per-step traces (settle / launch / steer): rust vs js");
}

// ====================================================================== golden: vehicles.test.mjs aggregates
#[test]
fn golden_test_scenarios_aggregates() {
    let g = golden("tests.json");
    let mut t = Table::new();
    for spec in &VEHICLES {
        let o = &g["tests"][spec.id];
        let n = spec.id;
        let st = sc_settle(spec);
        for i in 0..4 { t.cmp(&format!("{n} settle compression[{i}] (m)"), st.compression[i], f(&o["settle"]["compression"][i]), 0.05, 0.004); }
        t.cmp(&format!("{n} settle ride height y (m)"), st.y, f(&o["settle"]["y"]), 0.0, 0.01);
        t.cmp(&format!("{n} 12deg slope creep (m)"), sc_slope(spec), f(&o["slope"]["creep"]), 0.0, 0.05);
        for (sn, surf) in [("asphalt", s::ASPHALT), ("dirt", s::DIRT), ("snowroad", s::SNOWROAD)] {
            let r = sc_top(spec, surf);
            let j = &o["top"][sn];
            t.cmp(&format!("{n} {sn} top speed (m/s)"), r.vtop, f(&j["vtop"]), 0.03, 0.0);
            t.cmp(&format!("{n} {sn} 0-50 km/h (s)"), r.t50kmh, f(&j["t50kmh"]), 0.07, 0.1);
            t.cmp(&format!("{n} {sn} 0-100 km/h (s)"), r.t100kmh, f(&j["t100kmh"]), 0.07, 0.15);
            t.cmp(&format!("{n} {sn} 0-25 m/s (s)"), r.t25, f(&j["t25"]), 0.07, 0.15);
            t.cmp(&format!("{n} {sn} 100 m (s)"), r.t100m, f(&j["t100m"]), 0.07, 0.15);
            t.cmp(&format!("{n} {sn} braking 25->0 distance (m)"), r.brake_dist, f(&j["brakeDist"]), 0.07, 0.5);
            t.cmp(&format!("{n} {sn} braking 25->0 time (s)"), r.brake_time, f(&j["brakeTime"]), 0.07, 0.1);
        }
        let rc = sc_recover(spec);
        t.cmp(&format!("{n} recover yaw drift (rad)"), rc.yaw_drift, f(&o["recover"]["yawDrift"]), 0.0, 0.01);
        t.cmp(&format!("{n} drive-off speed after 2 s (m/s)"), sc_drive_off(spec), f(&o["driveOff"]["speed"]), 0.07, 0.3);
        t.cmp(&format!("{n} roof: upright after (s)"), sc_roof(spec), f(&o["roof"]["upAt"]), 0.1, 0.3);
        for (sn, surf) in [("asphalt", s::ASPHALT), ("dirt", s::DIRT), ("snowroad", s::SNOWROAD)] {
            let c = sc_corner(spec, surf);
            let j = &o["corner"][sn];
            t.cmp(&format!("{n} {sn} corner speed (m/s)"), c.vm, f(&j["vm"]), 0.05, 0.0);
            t.cmp(&format!("{n} {sn} corner radius (m)"), c.r, f(&j["R"]), 0.08, 0.0);
            t.cmp(&format!("{n} {sn} corner lateral g"), c.lat_g, f(&j["latG"]), 0.08, 0.0);
            t.cmp(&format!("{n} {sn} corner max slip (rad)"), c.max_beta, f(&j["maxBeta"]), 0.15, 0.03);
        }
    }
    t.finish("vehicles.test.mjs scenarios: rust vs js");
}

// ====================================================================== handling bench (dev/handling.mjs)
#[derive(Debug, Clone, Default)]
struct Probe { v: f64, r: f64, lat_g: f64, beta: f64, max_beta: f64, t90: Option<f64>, spun: bool, up: f64, straight: Option<f64>, total_turn: f64 }

fn release(p: &mut Physics, id: CarId) -> Option<f64> {
    let mut k = 0.0;
    while k < 4.0 / STEP {
        { let i = &mut p.car_mut(id).input; i.steer = 0.0; i.handbrake = false; i.throttle = 0.6; }
        p.update(STEP);
        let c = p.car(id);
        let hd = c.heading_yaw();
        let b = wrap(c.vel.x.atan2(c.vel.z) - hd);
        if b.abs() < 0.087 && c.ang_vel.y.abs() < 0.1 { return Some(k * STEP); }
        k += 1.0;
    }
    None
}

#[derive(Default, Clone, Copy)]
struct Opts { hb: Option<f64>, lift: bool, flick: bool, t: Option<f64> }
fn probe(spec: &VehicleSpec, surf: u8, v0: f64, steer: f64, o: Opts) -> Probe {
    let mut p = map_surf(surf, 1200.0, 120);
    let id = car_of(&mut p, spec, true);
    p.reset_car(id, -450.0, -450.0, PI / 4.0);
    let mut t = 0.0;
    while p.car(id).forward_speed < v0 && t < 30.0 {
        { let i = &mut p.car_mut(id).input; i.throttle = 1.0; i.steer = 0.0; }
        p.update(STEP); t += STEP;
    }
    let (mut beta, mut max_beta, mut r_sum, mut n, mut t90, mut spun, mut min_up) = (0.0f64, 0.0f64, 0.0f64, 0.0f64, None::<f64>, false, 1.0f64);
    let h0 = p.car(id).heading_yaw();
    let (mut total_turn, mut h_prev) = (0.0f64, h0);
    let tt_all = o.t.unwrap_or(4.0);
    let mut k = 0.0;
    while k < tt_all / STEP {
        let tt = k * STEP;
        let v = p.car(id).forward_speed;
        {
            let i = &mut p.car_mut(id).input;
            i.steer = if o.flick && tt < 0.35 { -steer * 0.7 } else { steer };
            i.handbrake = o.hb.map_or(false, |h| tt < h);
            i.throttle = if o.lift { 0.0 } else { ((v0 - v) * 0.6 + 0.3).clamp(-1.0, 1.0) };
        }
        p.update(STEP);
        let c = p.car(id);
        let (vx, vz) = (c.vel.x, c.vel.z);
        let sp = vx.hypot(vz);
        let hd = c.heading_yaw();
        let b = if sp > 2.0 { wrap(vx.atan2(vz) - hd) } else { 0.0 };
        max_beta = max_beta.max(b.abs());
        total_turn += wrap(hd - h_prev); h_prev = hd;
        let turned = wrap(hd - h0).abs();
        if t90.is_none() && turned > PI / 2.0 { t90 = Some(tt); }
        if b.abs() > 2.2 { spun = true; }
        min_up = min_up.min(c.r[4]);
        if tt > tt_all - 1.5 { r_sum += c.ang_vel.y.abs(); n += 1.0; beta += b.abs(); }
        k += 1.0;
    }
    let yaw_rate = r_sum / n;
    beta /= n;
    let sp = p.car(id).vel.x.hypot(p.car(id).vel.z);
    let straight = release(&mut p, id);
    Probe { v: sp, r: sp / yaw_rate.max(1e-3), lat_g: sp * yaw_rate / 9.81, beta, max_beta, t90, spun, up: min_up, straight, total_turn }
}

#[test]
fn golden_handling_bench() {
    let g = golden("bench.json");
    let mut t = Table::new();
    for spec in &VEHICLES {
        for (sn, surf) in [("asphalt", s::ASPHALT), ("dirt", s::DIRT), ("snowroad", s::SNOWROAD)] {
            let j = &g[spec.id][sn];
            let n = format!("{} {sn}", spec.id);
            for (key, v0) in [("full12", 12.0), ("full22", 22.0)] {
                let r = probe(spec, surf, v0, 1.0, Opts::default());
                let jj = &j[key];
                t.cmp(&format!("{n} {key} speed (m/s)"), r.v, f(&jj["v"]), 0.06, 0.4);
                t.cmp(&format!("{n} {key} radius (m)"), r.r, f(&jj["R"]), 0.1, 2.0);
                t.cmp(&format!("{n} {key} lateral g"), r.lat_g, f(&jj["latG"]), 0.1, 0.04);
                t.cmp(&format!("{n} {key} mean slip (rad)"), r.beta, f(&jj["beta"]), 0.15, 0.04);
                t.cmp(&format!("{n} {key} max slip (rad)"), r.max_beta, f(&jj["maxBeta"]), 0.15, 0.05);
                t.cmp(&format!("{n} {key} total turn (rad)"), r.total_turn, f(&jj["totalTurn"]), 0.05, 0.03);
                if let (Some(a), Some(b)) = (r.t90, jj["t90"].as_f64()) { t.cmp(&format!("{n} {key} 90deg in (s)"), a, b, 0.1, 0.1); }
                else if (f(&jj["totalTurn"]).abs() - PI / 2.0).abs() > 0.03 { t.cmp(&format!("{n} {key} 90deg reached (1/0)"), r.t90.is_some() as u8 as f64, (!jj["t90"].is_null()) as u8 as f64, 0.0, 0.0); }
                t.cmp(&format!("{n} {key} spun (1/0)"), r.spun as u8 as f64, jj["spun"].as_bool().unwrap() as u8 as f64, 0.0, 0.0);
                t.cmp(&format!("{n} {key} straight in (s)"), r.straight.unwrap_or(9.0), jj["straight"].as_f64().unwrap_or(9.0), 0.3, 0.35);
            }
            for (key, o, v0) in [
                ("hb14", Opts { hb: Some(0.6), t: Some(2.5), ..Default::default() }, 14.0),
                ("lift22", Opts { lift: true, t: Some(2.5), ..Default::default() }, 22.0),
                ("flick20", Opts { flick: true, t: Some(2.5), ..Default::default() }, 20.0),
            ] {
                let r = probe(spec, surf, v0, 1.0, o);
                let jj = &j[key];
                t.cmp(&format!("{n} {key} max slip (rad)"), r.max_beta, f(&jj["maxBeta"]), 0.15, 0.08);
                t.cmp(&format!("{n} {key} total turn (rad)"), r.total_turn, f(&jj["totalTurn"]), 0.05, 0.05);
                if let (Some(a), Some(b)) = (r.t90, jj["t90"].as_f64()) { t.cmp(&format!("{n} {key} 90deg in (s)"), a, b, 0.15, 0.15); }
                else if (f(&jj["totalTurn"]).abs() - PI / 2.0).abs() > 0.03 { t.cmp(&format!("{n} {key} 90deg reached (1/0)"), r.t90.is_some() as u8 as f64, (!jj["t90"].is_null()) as u8 as f64, 0.0, 0.0); }
                t.cmp(&format!("{n} {key} spun (1/0)"), r.spun as u8 as f64, jj["spun"].as_bool().unwrap() as u8 as f64, 0.0, 0.0);
                t.cmp(&format!("{n} {key} up"), r.up, f(&jj["up"]), 0.0, 0.05);
            }
        }
    }
    t.finish("handling bench: rust vs js");
}

// ====================================================================== reverse / start / coast / counter-steer
#[test]
fn golden_extras_reverse_start_coast_countersteer() {
    let g = golden("extras.json");
    let mut t = Table::new();
    for spec in &VEHICLES {
        let j = &g[spec.id];
        let n = spec.id;
        { // reverse
            let mut p = map_surf(s::ASPHALT, 1200.0, 120);
            let id = car_of(&mut p, spec, false);
            p.reset_car(id, 0.0, 0.0, 0.0);
            run(&mut p, 1.0, |_| {});
            let z0 = p.car(id).pos.z;
            let mut vmin = 0.0f64;
            run(&mut p, 6.0, |p| { p.car_mut(id).input.throttle = -1.0; vmin = vmin.min(p.car(id).forward_speed); });
            t.cmp(&format!("{n} reverse speed after 6 s (m/s)"), p.car(id).forward_speed, f(&j["reverse"]["v"]), 0.05, 0.2);
            t.cmp(&format!("{n} reverse distance (m)"), p.car(id).pos.z - z0, f(&j["reverse"]["dist"]), 0.05, 0.5);
            assert!(vmin > -spec.reverse_speed * 1.05 - 0.5, "{n}: reverse speed capped ({vmin})");
            p.car_mut(id).input.throttle = 1.0; run(&mut p, 1.0, |_| {});
            t.cmp(&format!("{n} then forward: speed after 1 s (m/s)"), p.car(id).forward_speed, f(&j["reverseThenForward"]["v"]), 0.0, 1.0);
        }
        { // standing start
            let mut p = map_surf(s::ASPHALT, 1200.0, 120);
            let id = car_of(&mut p, spec, false);
            p.reset_car(id, 0.0, -500.0, 0.0);
            run(&mut p, 1.0, |_| {});
            let z0 = p.car(id).pos.z;
            run(&mut p, 6.0, |p| { p.car_mut(id).input.throttle = 1.0; });
            let c = p.car(id);
            t.cmp(&format!("{n} start: speed after 6 s (m/s)"), c.forward_speed, f(&j["start6s"]["v"]), 0.04, 0.0);
            t.cmp(&format!("{n} start: distance after 6 s (m)"), c.pos.z - z0, f(&j["start6s"]["dist"]), 0.04, 0.0);
            t.cmp(&format!("{n} start: gear"), c.gear as f64, f(&j["start6s"]["gear"]), 0.0, 0.0);
            t.cmp(&format!("{n} start: rpm"), c.rpm, f(&j["start6s"]["rpm"]), 0.0, 0.05);
        }
        { // coast
            let mut p = map_surf(s::ASPHALT, 2400.0, 300);
            let id = car_of(&mut p, spec, false);
            p.reset_car(id, 0.0, -1100.0, 0.0);
            let v0 = (spec.top_speed * 0.8).min(30.0);
            while p.car(id).forward_speed < v0 { p.car_mut(id).input.throttle = 1.0; p.update(STEP); }
            let z0 = p.car(id).pos.z;
            p.car_mut(id).input.throttle = 0.0;
            run(&mut p, 3.0, |_| {});
            t.cmp(&format!("{n} coast: speed after 3 s (m/s)"), p.car(id).forward_speed, f(&j["coast"]["v3s"]), 0.03, 0.0);
            t.cmp(&format!("{n} coast: distance (m)"), p.car(id).pos.z - z0, f(&j["coast"]["dist"]), 0.03, 0.0);
        }
        { // counter-steer
            let mut p = map_surf(s::DIRT, 1200.0, 120);
            let id = car_of(&mut p, spec, false);
            p.reset_car(id, -450.0, -450.0, PI / 4.0);
            while p.car(id).forward_speed < 20.0 { p.car_mut(id).input.throttle = 1.0; p.update(STEP); }
            let mut max_b = 0.0f64;
            run(&mut p, 0.35, |p| { let i = &mut p.car_mut(id).input; i.steer = -0.7; i.throttle = 0.6; });
            run(&mut p, 0.5, |p| { let i = &mut p.car_mut(id).input; i.steer = 1.0; i.throttle = 0.6; max_b = max_b.max(p.car(id).beta.abs()); });
            let (mut rec, mut tt) = (None::<f64>, 0.0);
            run(&mut p, 4.0, |p| {
                { let i = &mut p.car_mut(id).input; i.steer = 0.0; i.throttle = 0.6; }
                tt += STEP;
                let c = p.car(id);
                max_b = max_b.max(c.beta.abs());
                if rec.is_none() && c.beta.abs() < 0.087 && c.ang_vel.y.abs() < 0.1 { rec = Some(tt); }
            });
            t.cmp(&format!("{n} counter-steer: max slip (rad)"), max_b, f(&j["counterSteer"]["maxBeta"]), 0.2, 0.04);
            t.cmp(&format!("{n} counter-steer: recovered after (s)"), rec.unwrap_or(9.0), f(&j["counterSteer"]["recoverT"]), 0.3, 0.3);
        }
    }
    t.finish("reverse / standing start / coast / counter-steer: rust vs js");
}

// ====================================================================== scripted trajectories on flat ground
fn scripted(spec: &VehicleSpec, surf: u8) -> Vec<Vec<f64>> {
    let mut p = map_surf(surf, 1200.0, 120);
    let id = car_of(&mut p, spec, true);
    p.reset_car(id, -450.0, -450.0, PI / 4.0);
    let mut rows = vec![];
    let row = |p: &Physics, t: f64| { let c = p.car(id); vec![t, c.pos.x, c.pos.z, c.heading_yaw(), c.vel.x.hypot(c.vel.z), c.forward_speed, c.beta, c.gear as f64, c.rpm] };
    let mut k = 0.0;
    while k < 10.0 / STEP {
        let t = k * STEP;
        {
            let i = &mut p.car_mut(id).input;
            i.handbrake = false; i.brake = 0.0; i.steer = 0.0; i.throttle = 1.0;
            if t >= 3.0 && t < 5.0 { i.steer = 1.0; }
            else if t >= 5.0 && t < 6.0 { i.steer = -1.0; i.throttle = 0.5; }
            else if t >= 6.0 && t < 7.0 { i.handbrake = t < 6.6; }
            else if t >= 7.0 && t < 8.5 { i.throttle = -1.0; }
            else if t >= 8.5 { i.steer = 0.3; }
        }
        if (k as u64) % 15 == 0 { rows.push(row(&p, t)); }
        p.update(STEP);
        k += 1.0;
    }
    rows.push(row(&p, 10.0));
    rows
}

#[test]
fn golden_scripted_trajectories() {
    let g = golden("trajectories.json");
    let mut t = Table::new();
    for spec in &VEHICLES {
        for (sn, surf) in [("asphalt", s::ASPHALT), ("dirt", s::DIRT)] {
            let js = g[spec.id][sn]["rows"].as_array().unwrap();
            let rs = scripted(spec, surf);
            assert_eq!(js.len(), rs.len());
            // exact trajectories diverge (rapier != cannon in the contact solver, f32 vs f64,
            // chaotic slides): compare the travelled path loosely and the speed profile
            let (mut dmax, mut dvmax, mut dh) = (0.0f64, 0.0f64, 0.0f64);
            for (a, b) in rs.iter().zip(js) {
                dmax = dmax.max((a[1] - f(&b[1])).hypot(a[2] - f(&b[2])));
                dvmax = dvmax.max((a[4] - f(&b[4])).abs());
                dh = dh.max(wrap(a[3] - f(&b[3])).abs());
            }
            let (l, jl) = (rs.last().unwrap(), js.last().unwrap());
            t.rows.push(format!("{:<8} {:<7} max |dpos| {dmax:.2} m  max |dspeed| {dvmax:.2} m/s  max |dheading| {dh:.3} rad   end ({:.1},{:.1}) js ({:.1},{:.1})",
                spec.id, sn, l[1], l[2], f(&jl[1]), f(&jl[2])));
            if dmax > 6.0 || dvmax > 3.0 || dh > 0.5 { t.fails.push(format!("{} {sn}: dpos {dmax:.2} dspeed {dvmax:.2} dheading {dh:.3}", spec.id)); }
        }
    }
    t.finish("scripted trajectories (10 s, 0.25 s samples): rust vs js");
}

// ====================================================================== real map (seed 11), thumb driver
/// The real map as the JS world.js samples it: full height grid, and the surface inputs
/// (`roadDist`, `roadType`, `ground`) for the window the scenarios use (from golden/vehicle/map11.json).
struct RealGround {
    g: GridGround,
    win: (usize, usize, usize, usize), // i0, j0, w, h
    road_dist: Vec<f32>,
    road_type: Vec<u8>,
    ground: Vec<u8>,
}
impl RealGround {
    fn load() -> (RealGround, Value) {
        let m = golden("map11.json");
        let n = m["N"].as_u64().unwrap() as usize;
        let heights: Vec<f32> = m["heights"].as_array().unwrap().iter().map(|v| v.as_f64().unwrap() as f32).collect();
        let w = &m["win"];
        let digits = |k: &str| -> Vec<u8> { m[k].as_str().unwrap().bytes().map(|b| b - b'0').collect() };
        let rg = RealGround {
            g: GridGround { grid: TerrainGrid::new(n, f(&m["cell"]), f(&m["half"]), heights), surf: 0 },
            win: (w["i0"].as_u64().unwrap() as usize, w["j0"].as_u64().unwrap() as usize, w["w"].as_u64().unwrap() as usize, w["h"].as_u64().unwrap() as usize),
            road_dist: m["roadDist"].as_array().unwrap().iter().map(|v| v.as_f64().unwrap() as f32).collect(),
            road_type: digits("roadType"),
            ground: digits("ground"),
        };
        (rg, m)
    }
    fn at(&self, i: usize, j: usize) -> Option<usize> {
        let (i0, j0, w, h) = self.win;
        if i < i0 || j < j0 || i >= i0 + w || j >= j0 + h { None } else { Some((j - j0) * w + (i - i0)) }
    }
}
impl Ground for RealGround {
    fn height_at(&self, x: f32, z: f32) -> f32 { self.g.height_at(x, z) }
    fn normal_at(&self, x: f32, z: f32) -> ([f32; 3], f32) { self.g.normal_at(x, z) }
    fn surface_at(&self, x: f32, z: f32) -> u8 {
        let (n, cell, half) = (self.g.grid.n, self.g.grid.cell as f32, self.g.grid.half as f32);
        let ki = (((x + half) / cell).round().clamp(0.0, n as f32)) as usize;
        let kj = (((z + half) / cell).round().clamp(0.0, n as f32)) as usize;
        let Some(k) = self.at(ki, kj) else { return s::DIRT };
        // roadDistAt: bilinear
        let hi = n as f32 - 1e-4;
        let fx = ((x + half) / cell).clamp(0.0, hi);
        let fz = ((z + half) / cell).clamp(0.0, hi);
        let (i, j) = (fx as usize, fz as usize);
        let (u, w) = (fx - i as f32, fz - j as f32);
        let d = |ii: usize, jj: usize| self.at(ii, jj).map_or(99.0, |k| self.road_dist[k]);
        let rd = (d(i, j) * (1.0 - u) + d(i + 1, j) * u) * (1.0 - w) + (d(i, j + 1) * (1.0 - u) + d(i + 1, j + 1) * u) * w;
        let rt = self.road_type[k];
        if rd < 4.2 && rt != 0 { [0, s::ASPHALT, s::DIRT, s::SNOWROAD][rt as usize] } else { self.ground[k] }
    }
}

#[test]
fn real_map_heightfield_matches_ground() {
    let (rg, _) = RealGround::load();
    let grid = rg.g.grid.clone();
    let phys = Physics::new(grid, Arc::new(rg));
    let (rg, _) = RealGround::load();
    let mut worst = 0.0f64;
    for k in 0..500 {
        let x = -480.0 + (k as f64 * 97.31) % 960.0;
        let z = -480.0 + (k as f64 * 61.77) % 960.0;
        let hr = phys.terrain_height_ray(x, z).unwrap();
        worst = worst.max((hr - rg.height_at(x as f32, z as f32) as f64).abs());
    }
    assert!(worst < 5e-3, "real map: heightfield vs height_at worst {worst}");
}

struct Thumb { dist: f64, off_t: f64, flips: u32, avg_v: f64, rows: Vec<[f64; 7]> }
fn thumb(spec: &VehicleSpec, seconds: f64) -> Thumb {
    let (rg, m) = RealGround::load();
    let pts: Vec<[f64; 5]> = m["loop"].as_array().unwrap().iter().map(|p| std::array::from_fn(|i| f(&p[i]))).collect();
    let phys = Physics::new(rg.g.grid.clone(), Arc::new(rg));
    thumb_on(phys, pts, m["spawn"]["idx"].as_i64().unwrap(), spec, seconds)
}
/// The thumb driver of dev/thumb.mjs on a physics world; `pts` = loop road points [x, z, tx, tz, type].
fn thumb_on(mut phys: Physics, pts: Vec<[f64; 5]>, spawn_idx: i64, spec: &VehicleSpec, seconds: f64) -> Thumb {
    let n_p = pts.len() as i64;
    let id = phys.add_vehicle(spec, true);
    phys.car_mut(id).assist = 1.0;
    let mut idx = spawn_idx;
    let pt = |i: i64| pts[i.rem_euclid(n_p) as usize];
    let p0 = pt(idx);
    phys.reset_car(id, p0[0] + p0[3] * 2.2, p0[1] - p0[2] * 2.2, p0[2].atan2(p0[3]));
    const MU: [f64; 4] = [0.0, 1.05, 0.82, 0.66];
    const DEC: [f64; 4] = [0.0, 9.5, 7.5, 5.5];
    let (mut t, mut dist, mut off_t, mut flips, mut was_up, mut v_sum, mut n_s) = (0.0f64, 0.0f64, 0.0f64, 0u32, true, 0.0f64, 0.0f64);
    let mut rows = vec![];
    while t < seconds {
        let (pos, hdg, v) = { let c = phys.car(id); (c.pos, c.heading_yaw(), c.forward_speed) };
        let (mut best, mut bd) = (idx, f64::INFINITY);
        for k in -5..=30i64 {
            let q = pt(idx + k);
            let d = (q[0] - pos.x).powi(2) + (q[1] - pos.z).powi(2);
            if d < bd { bd = d; best = idx + k; }
        }
        if best > idx { dist += (best - idx) as f64 * 2.0; }
        idx = best.rem_euclid(n_p);
        let look = ((10.0 + v.max(0.0) * 0.55) / 2.0).round() as i64;
        let q = pt(idx + look);
        let (tx, tz) = (q[0] + q[3] * 2.0, q[1] - q[2] * 2.0);
        let err = wrap((tx - pos.x).atan2(tz - pos.z) - hdg);
        let steer = if err > 0.06 { 1.0 } else if err < -0.06 { -1.0 } else { 0.0 };
        let mut v_req = f64::INFINITY;
        let mut k = 2;
        while k < 50 {
            let (a, b) = (pt(idx + k - 2), pt(idx + k + 2));
            let d = wrap(b[2].atan2(b[3]) - a[2].atan2(a[3])).abs();
            if d >= 1e-4 {
                let r = 8.0 / d;
                let mu = MU[a[4] as usize];
                let vc = (mu * 9.81 * r).sqrt();
                v_req = v_req.min((vc * vc + 2.0 * DEC[a[4] as usize] * ((k * 2 - 6) as f64).max(0.0)).sqrt());
            }
            k += 2;
        }
        let thr = if v < 4.0 { 1.0 } else if v > v_req + 1.0 || err.abs() > 0.9 { -1.0 } else if v > v_req - 1.0 || err.abs() > 0.5 { 0.0 } else { 1.0 };
        { let i = &mut phys.car_mut(id).input; i.steer = steer; i.throttle = thr; i.brake = if thr == 0.0 { 0.12 } else { 0.0 }; }
        if ((t / STEP).round() as i64) % 30 == 0 { rows.push([t, pos.x, pos.y, pos.z, hdg, v, dist]); }
        phys.update(STEP);
        t += STEP;
        let off = bd.sqrt() - 4.2;
        if off > 1.0 { off_t += STEP; }
        let up = phys.car(id).r[4] > 0.3;
        if !up && was_up { flips += 1; }
        was_up = up;
        v_sum += v; n_s += 1.0;
    }
    Thumb { dist, off_t, flips, avg_v: v_sum / n_s, rows }
}

#[test]
fn golden_real_map_thumb_driver() {
    let g = golden("thumb.json");
    let mut t = Table::new();
    let (mut d_sum, mut d_js, mut flips, mut flips_js) = (0.0, 0.0, 0.0, 0.0);
    for spec in &VEHICLES {
        let j = &g[spec.id];
        let r = thumb(spec, 40.0);
        let n = spec.id;
        // a closed-loop (bang-bang steering) run on a bumpy road amplifies every difference: the
        // first seconds must agree closely, then the run is compared in aggregate over the 4 cars
        let mut d5 = vec![];
        for (k, (a, b)) in r.rows.iter().zip(j["rows"].as_array().unwrap()).enumerate() {
            if k % 10 == 0 { d5.push((a[1] - f(&b[1])).hypot(a[3] - f(&b[3]))); }
        }
        t.rows.push(format!("{n:<8} thumb: distance to the js car at t = 0, 5, 10, 15, ... s (m): {}", d5.iter().map(|d| format!("{d:.1}")).collect::<Vec<_>>().join(" ")));
        if d5[1] > 1.0 || d5[2] > 3.0 { t.fails.push(format!("{n}: drifted from the js car too early: {d5:?}")); }
        t.cmp(&format!("{n} thumb: distance along the road in 40 s (m)"), r.dist, f(&j["dist"]), 1.0, 0.0);
        t.cmp(&format!("{n} thumb: mean speed (m/s)"), r.avg_v, f(&j["avgV"]), 1.0, 0.0);
        t.cmp(&format!("{n} thumb: time off the carriageway (s)"), r.off_t, f(&j["offT"]), 1.0, 0.0);
        d_sum += r.dist; d_js += f(&j["dist"]); flips += r.flips as f64; flips_js += f(&j["flips"]);
    }
    t.cmp("all 4: distance along the road (m)", d_sum, d_js, 0.12, 0.0);
    t.cmp("all 4: flips", flips, flips_js, 0.0, 2.0);
    t.finish("real map (seed 11) thumb driver, 40 s: rust vs js");
}

// ====================================================================== static obstacles, streaming, events
struct ObstRes { t_hit: f64, intensity: f64, kind: Option<ObstacleKind>, min_speed: f64, max_lat: f64, z_end: f64, up: f64, heading_end: f64, n_events: usize }
fn sc_obstacle(spec: &VehicleSpec, dx: f64, o: (f32, f32, f32, ObstacleKind, ObstacleShape), v0: f64) -> ObstRes {
    let mut p = map_surf(s::ASPHALT, 600.0, 240);
    let id = car_of(&mut p, spec, true);
    p.add_obstacle(Obstacle { x: dx as f32, z: 0.0, r: o.0, y0: o.1 + 0.5, y1: o.2 + 0.5, kind: o.3, shape: o.4 });
    p.reset_car(id, 0.0, -60.0, 0.0);
    let (mut t, mut t_hit, mut inten, mut kind, mut max_lat, mut min_speed, mut up, mut n_ev) = (0.0, f64::NAN, 0.0, None, 0.0f64, f64::INFINITY, 1.0f64, 0usize);
    let mut k = 0.0;
    while k < 8.0 / STEP {
        { let c = p.car_mut(id); c.input.throttle = if c.forward_speed < v0 { 1.0 } else { 0.0 }; c.input.brake = 0.0; }
        p.update(STEP); t += STEP;
        for e in p.drain_events() {
            if let PhysEvent::Obstacle { intensity, kind: kd, .. } = e {
                if t_hit.is_nan() { t_hit = t; inten = intensity; kind = Some(kd); }
                n_ev += 1;
            }
        }
        if !t_hit.is_nan() { let c = p.car(id); max_lat = max_lat.max((c.pos.x - dx).abs()); min_speed = min_speed.min(c.forward_speed); up = up.min(c.r[4]); }
        k += 1.0;
    }
    let c = p.car(id);
    ObstRes { t_hit, intensity: inten, kind, min_speed, max_lat, z_end: c.pos.z, up, heading_end: c.heading_yaw(), n_events: n_ev }
}

#[test]
fn golden_static_obstacles_hits() {
    use ObstacleKind::*; use ObstacleShape::*;
    let g = golden("obstacles.json");
    let mut t = Table::new();
    let scs: [(&str, f64, (f32, f32, f32, ObstacleKind, ObstacleShape)); 4] = [
        ("tree", 0.0, (0.4, -1.0, 6.0, Wood, Cylinder)),
        ("treeOffset", 0.6, (0.4, -1.0, 6.0, Wood, Cylinder)),
        ("rock", 0.3, (1.6, -2.0, 2.5, Rock, Sphere)),
        ("outcrop", 0.0, (3.0, -2.0, 8.0, Rock, Cylinder)),
    ];
    for spec in &VEHICLES {
        for (name, dx, o) in scs {
            for v0 in [10.0, 20.0] {
                let r = sc_obstacle(spec, dx, o, v0);
                let j = &g[spec.id][format!("{name}@{v0}")];
                let n = format!("{} {name}@{v0}", spec.id);
                assert!(r.t_hit.is_finite(), "{n}: no obstacle event");
                assert_eq!(r.kind, Some(o.3), "{n}: event kind");
                // the car must stop at the obstacle (no tunnelling), upright, with the JS stop position
                assert!(r.z_end < 0.0 && r.up > 0.9, "{n}: z_end {} up {}", r.z_end, r.up);
                // head-on hits and the outcrop are deterministic geometry: tight. A fast glancing hit
                // (offset tree / sphere at 20 m/s) is a chaotic friction/restitution exchange whose
                // outcome differs between the two solvers: loose, but the car must stay upright and
                // not get through
                let glancing = (name == "treeOffset" || name == "rock") && v0 > 15.0;
                let (tz, tl, th) = if glancing { (1.8, 2.2, 0.9) } else { (0.5, 0.6, 0.35) };
                t.cmp(&format!("{n} hit time (s)"), r.t_hit, f(&j["tHit"]), 0.0, 0.12);
                t.cmp(&format!("{n} event intensity"), r.intensity, f(&j["intensity"]), 0.0, 0.12);
                t.cmp(&format!("{n} resting z (m)"), r.z_end, f(&j["zEnd"]), 0.0, tz);
                t.cmp(&format!("{n} sideways travel (m)"), r.max_lat, f(&j["maxLat"]), 0.0, tl);
                t.cmp(&format!("{n} heading after (rad)"), r.heading_end, f(&j["headingEnd"]), 0.0, th);
                t.cmp(&format!("{n} rebound (min speed, m/s, informative)"), r.min_speed, f(&j["minSpeed"]), 0.0, 3.0);
                let _ = r.n_events;
            }
        }
    }
    t.finish("static obstacle hits: rust vs js");
}

#[test]
fn statics_stream_in_and_out_around_the_cars() {
    let mut p = map_surf(s::ASPHALT, 600.0, 240);
    let id = car_of(&mut p, &CABRI, true);
    for k in 0..20 {
        p.add_obstacle(Obstacle { x: -250.0 + k as f32 * 25.0, z: 0.0, r: 0.4, y0: 0.0, y1: 5.0, kind: ObstacleKind::Wood, shape: ObstacleShape::Cylinder });
    }
    assert_eq!(p.streamed_statics(), 0);
    p.reset_car(id, -250.0, 20.0, 0.0);
    let near = p.streamed_statics();
    assert!(near >= 2 && near <= 8, "streamed {near}");
    // drive on: statics ahead come in, those behind go out, never more than the 5x5 grid cells
    p.car_mut(id).input.throttle = 1.0;
    let mut max_n = 0;
    run(&mut p, 20.0, |p| { max_n = max_n.max(p.streamed_statics()); });
    assert!(max_n <= 9, "{max_n}");
    let c = p.car(id);
    assert!(c.pos.x > -250.0 + 100.0 || c.pos.z > 100.0, "car moved: {:?}", c.pos);
    // teleporting far away and streaming now drops them all
    p.reset_car(id, 250.0, 280.0, 0.0);
    p.stream_now();
    assert_eq!(p.streamed_statics(), 0);
}

#[test]
fn reset_car_avoids_a_trunk() {
    let mut p = map_surf(s::ASPHALT, 600.0, 240);
    let id = car_of(&mut p, &CABRI, true);
    p.add_obstacle(Obstacle { x: 10.0, z: 10.0, r: 0.5, y0: 0.0, y1: 5.0, kind: ObstacleKind::Wood, shape: ObstacleShape::Cylinder });
    p.reset_car(id, 10.0, 10.0, 0.0);
    let c = p.car(id);
    let d = ((c.pos.x - 10.0).powi(2) + (c.pos.z - 10.0).powi(2)).sqrt();
    assert!(d >= 3.1, "respawned {d} m from the trunk");
}

#[test]
fn land_and_scrape_events() {
    let mut p = default_map();
    let id = car_of(&mut p, &CABRI, true);
    p.reset_car(id, 0.0, 0.0, 0.0);
    run(&mut p, 1.0, |_| {});
    p.drain_events();
    // drop the car from 4 m: it is airborne for ~0.9 s, then lands
    { let c = p.car_mut(id); let pos = c.pos + glam::DVec3::Y * 4.0; let q = c.q; c.set_pose(pos, q); }
    let mut land = None;
    run(&mut p, 3.0, |p| { for e in p.drain_events() { if let PhysEvent::Land { intensity, .. } = e { land = Some(intensity); } } });
    let l = land.expect("a land event");
    assert!(l > 0.5 && l <= 1.0, "land intensity {l}");
    // the roof test lands hard on the hull: scrape events
    let mut p = default_map();
    let id = car_of(&mut p, &BISON, true);
    p.reset_car(id, 0.0, 0.0, 0.0);
    { let c = p.car_mut(id); let pos = c.pos + glam::DVec3::Y * 3.0; c.set_pose(pos, glam::DQuat::from_xyzw(0.0, 0.0, 1.0, 0.0)); }
    let mut scrape = false;
    run(&mut p, 2.0, |p| { for e in p.drain_events() { if matches!(e, PhysEvent::Scrape { .. }) { scrape = true; } } });
    assert!(scrape, "the hull hits the ground hard: scrape");
}

#[test]
fn interpolated_pose_follows_the_fixed_steps() {
    let mut p = default_map();
    let id = car_of(&mut p, &CABRI, true);
    p.reset_car(id, 0.0, -100.0, 0.0);
    run(&mut p, 2.0, |p| { p.car_mut(id).input.throttle = 1.0; });
    // a half step: one update of 1.5 steps does one step and leaves a half-step remainder
    let before = p.car(id).pos;
    let n = p.update(STEP * 1.5);
    assert_eq!(n, 1);
    let c = p.car(id);
    let (rp, _) = p.render_pose(id);
    let mid = (c.prev_pos.lerp(c.pos, 0.5)).as_vec3();
    assert!((rp - mid).length() < 1e-4, "render pose halfway between the last two steps");
    assert!((c.prev_pos - before).length() < 1e-6);
    // 0.5 of a step more completes the second step
    assert_eq!(p.update(STEP * 0.5), 1);
    // a huge frame time is capped (0.1 s = 6 steps)
    assert_eq!(p.update(5.0), 6);
}

#[test]
fn world_rs_is_a_usable_ground_and_drives_like_the_js_map() {
    use hp_sim::world::World;
    let w = World::new(11);
    let g = golden("thumb.json");
    let grid = TerrainGrid::new(w.n, w.cell, w.half, w.heights.clone());
    // the heightfield built from the Rust world has the world's own triangulation
    let phys = Physics::new(grid.clone(), Arc::new(World::new(11)));
    let mut worst = 0.0f64;
    for k in 0..300 {
        let x = -480.0 + (k as f64 * 97.31) % 960.0;
        let z = -480.0 + (k as f64 * 61.77) % 960.0;
        worst = worst.max((phys.terrain_height_ray(x, z).unwrap() - w.height_at(x, z)).abs());
    }
    assert!(worst < 5e-3, "World heightfield vs height_at {worst}");
    // a thumb-driven cabri on the Rust world: 10 s, the same place as the JS car (the first
    // seconds are not chaotic yet)
    let pts: Vec<[f64; 5]> = w.roads[w.loop_idx].pts.iter().map(|p| [p.x, p.z, p.tx, p.tz, p.ty as f64]).collect();
    let r = thumb_on(phys, pts, w.spawn.idx as i64, &CABRI, 10.0);
    let js = g["cabri"]["rows"].as_array().unwrap();
    let (a, b) = (r.rows.last().unwrap(), &js[r.rows.len() - 1]);
    let d = (a[1] - f(&b[1])).hypot(a[3] - f(&b[3]));
    eprintln!("World::new(11), cabri thumb 10 s: {:.1} m from the js car (rust ({:.1}, {:.1}) js ({:.1}, {:.1}))", d, a[1], a[3], f(&b[1]), f(&b[3]));
    assert!(d < 4.0, "{d}");
}
