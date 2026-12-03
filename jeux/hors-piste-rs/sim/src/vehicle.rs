//! One drivable vehicle, ported line by line from `../hors-piste/src/vehicle.js`.
//!
//! cannon's `RaycastVehicle` provides the raycast suspension (reproduced here: `cast_ray`,
//! `update_suspension`, suspension impulses, wheel rotation); the tyres are our own (`tyres`, in
//! place of cannon's all-or-nothing friction): slip-angle lateral force with a peak and a slide,
//! load sensitivity, anti-roll bars, drive/brake forces below the axle. Engine with a torque
//! curve and an automatic gearbox, engine braking, ABS/TC/ESP-like driver aids, handbrake,
//! parking hold, aero, deep-snow drag, analytic chassis-vs-ground contacts and self-righting.
//!
//! The car owns its chassis state (position, orientation, velocities, force/torque accumulators)
//! in `f64` and does not know rapier: `physics.rs` copies the state in and out of a rapier body
//! around the contact solver and the position integration, and supplies the ray caster.
//! Local axes: +z forward, +y up, +x left.

use crate::ground::Ground;
use crate::vehicles::{s, Drive, LOOSE, SURF_GRIP, SURF_ROLL, VehicleSpec};
use glam::{DMat3, DQuat, DVec3};

pub const G: f64 = 9.81;

#[inline]
fn sign(x: f64) -> f64 {
    if x > 0.0 { 1.0 } else if x < 0.0 { -1.0 } else { 0.0 }
}
#[inline]
fn clamp(x: f64, lo: f64, hi: f64) -> f64 {
    x.max(lo).min(hi)
}

/// Result of a wheel ray cast.
#[derive(Clone, Copy, Debug)]
pub struct RayHit {
    /// Distance from the ray origin.
    pub distance: f64,
    /// Unit surface normal at the hit.
    pub normal: DVec3,
}

/// What the wheel rays hit: terrain + static obstacles (never cars or props).
pub trait RayCaster {
    fn cast(&self, from: DVec3, dir: DVec3, max_len: f64) -> Option<RayHit>;
}

/// Driver inputs.
#[derive(Clone, Copy, Debug, Default)]
pub struct Input {
    pub steer: f64,
    pub throttle: f64,
    pub brake: f64,
    pub handbrake: bool,
}

/// Events a car raises in a step (physics.rs turns them into `PhysEvent`s).
#[derive(Clone, Copy, Debug, PartialEq)]
pub enum CarEvent {
    Scrape(f64),
    Land(f64),
    Nan,
}

/// Wheel state: the `car.wheels[i]` of the JS (render/audio telemetry) plus the cannon
/// `WheelInfo` internals.
#[derive(Clone, Debug)]
pub struct Wheel {
    // --- spec
    pub x: f64,
    pub y: f64,
    pub z: f64,
    pub front: bool,
    pub radius: f64,
    // --- telemetry (set in post_step)
    pub compression: f64,
    pub grounded: bool,
    pub contact: DVec3,
    pub normal: DVec3,
    pub load: f64,
    pub surf: u8,
    /// Accumulated wheel rotation (rad), as `-wi.rotation`.
    pub spin: f64,
    pub slip: f64,
    pub steer_angle: f64,
    pub susp_len: f64,
    pub submerged: f64,
    // --- cannon WheelInfo
    pub steering: f64,
    pub rotation: f64,
    pub delta_rotation: f64,
    pub is_in_contact: bool,
    pub suspension_length: f64,
    pub suspension_force: f64,
    pub suspension_relative_velocity: f64,
    pub clipped_inv_contact_dot_suspension: f64,
    pub hit_point: DVec3,
    pub hit_normal: DVec3,
    pub connection_world: DVec3,
    pub direction_world: DVec3,
}

/// Tyre/tuning defaults (`spec.tyre` is undefined for every vehicle in the JS).
mod ty {
    pub const PEAK: f64 = 0.1;
    pub const SLIDE: f64 = 0.85;
    pub const TC_FLOOR: f64 = 0.12;
    pub const ARB_FRONT: f64 = 1.4;
    pub const ARB_REAR: f64 = 0.6;
    pub const ANTI_PITCH: f64 = 0.35;
    pub const REAR_GRIP: f64 = 1.06;
    pub const YAW_FOLLOW: f64 = 0.5;
    pub const BITE: f64 = 1.0;
}

/// Box inertia of the chassis' AABB, as cannon's `Body.updateMassProperties` computes it,
/// times the spec's `inertiaMul`.
pub fn chassis_inertia(spec: &VehicleSpec) -> DVec3 {
    let (mut lo, mut hi) = (DVec3::splat(f64::INFINITY), DVec3::splat(f64::NEG_INFINITY));
    for c in &spec.chassis {
        let h = DVec3::from(c.half);
        let o = DVec3::from(c.offset);
        lo = lo.min(o - h);
        hi = hi.max(o + h);
    }
    let e = (hi - lo) / 2.0;
    let m = spec.mass;
    let ix = 1.0 / 12.0 * m * (2.0 * e.y * 2.0 * e.y + 2.0 * e.z * 2.0 * e.z);
    let iy = 1.0 / 12.0 * m * (2.0 * e.x * 2.0 * e.x + 2.0 * e.z * 2.0 * e.z);
    let iz = 1.0 / 12.0 * m * (2.0 * e.y * 2.0 * e.y + 2.0 * e.x * 2.0 * e.x);
    DVec3::new(ix * spec.inertia_mul[0], iy * spec.inertia_mul[1], iz * spec.inertia_mul[2])
}

fn hull_points(b: &crate::vehicles::BodyBox) -> Vec<DVec3> {
    let mut h = Vec::with_capacity(17);
    for x in [b.min_x, b.max_x] {
        for z in [b.min_z, b.max_z] {
            h.push(DVec3::new(x, b.min_y + 0.06, z));
            h.push(DVec3::new(x * 0.85, b.max_y, z * 0.75));
        }
    }
    h.push(DVec3::new(0.0, b.min_y, b.max_z));
    h.push(DVec3::new(0.0, b.min_y, b.min_z));
    h.push(DVec3::new(b.min_x, b.min_y, 0.0));
    h.push(DVec3::new(b.max_x, b.min_y, 0.0));
    let my = (b.min_y + b.max_y) / 2.0;
    h.push(DVec3::new(b.min_x, my, b.max_z));
    h.push(DVec3::new(b.max_x, my, b.max_z));
    h.push(DVec3::new(b.min_x, my, b.min_z));
    h.push(DVec3::new(b.max_x, my, b.min_z));
    h.push(DVec3::new(0.0, b.max_y + 0.05, 0.0));
    h
}

/// A vehicle: chassis state + wheels + driver state.
pub struct Car {
    pub spec: VehicleSpec,
    pub id: usize,
    pub is_player: bool,
    pub active: bool,

    // --- chassis (authoritative copy; physics.rs syncs it with the rapier body)
    pub pos: DVec3,
    pub q: DQuat,
    pub vel: DVec3,
    pub ang_vel: DVec3,
    /// Previous-step pose, for render interpolation.
    pub prev_pos: DVec3,
    pub prev_q: DQuat,
    /// Interpolated pose (`rpos` / `rq` of the JS), refreshed by `Physics::update`.
    pub rpos: DVec3,
    pub rq: DQuat,
    pub force: DVec3,
    pub torque: DVec3,
    /// Principal inertia (local diagonal), after `inertiaMul`.
    pub inertia: DVec3,
    inv_inertia: DVec3,
    inv_inertia_world: DMat3,
    pub mass: f64,
    inv_mass: f64,
    /// Set when `pos`/`q` were changed from outside: physics.rs pushes them to the rapier body.
    pub pose_dirty: bool,

    /// Row-major rotation matrix of the chassis (`R` in the JS): columns are local x (left),
    /// y (up), z (forward) in world.
    pub r: [f64; 9],

    // --- driver / telemetry
    pub steer: f64,
    pub steer_in: f64,
    pub throttle: f64,
    pub brake: f64,
    pub input: Input,
    pub wheels: [Wheel; 4],
    pub speed: f64,
    pub forward_speed: f64,
    pub rpm: f64,
    pub rpm_n: f64,
    /// 1-based gear shown to the player.
    pub gear: usize,
    pub gear_idx: usize,
    pub shift_t: f64,
    pub load: f64,
    pub skid: f64,
    pub wade: f64,
    pub airborne: bool,
    pub air_time: f64,
    pub surface: u8,
    pub grounded_count: usize,
    pub submersion: f64,
    /// Body slip angle (+ = sliding toward the car's left).
    pub beta: f64,
    pub events: Vec<CarEvent>,
    pub flipped_time: f64,
    pub time: f64,
    /// Strength of the stability guard (`car.assist`, 1 by default).
    pub assist: f64,

    // --- internals
    driven: [bool; 4],
    torque_split: [f64; 4],
    hull: Vec<DVec3>,
    front_z: f64,
    prev_vel_yaw: Option<f64>,
    wv: f64,
    drive: f64,
    tyre_lat: [f64; 4],
    tyre_grip: [f64; 4],
    tyre_fx: [f64; 4],
    tyre_brake: [bool; 4],
    tyre_slip: [f64; 4],
    arb_f: [f64; 4],
    k_arb: f64,
    fz0: f64,
    max_suspension_force: f64,
    surf_count: [u32; 8],
    pend: Vec<(DVec3, DVec3)>,
}

impl Car {
    pub fn new(spec: VehicleSpec, id: usize, is_player: bool) -> Car {
        let wheels = std::array::from_fn(|i| {
            let w = spec.wheels[i];
            Wheel {
                x: w.x, y: w.y, z: w.z, front: w.front, radius: w.radius,
                compression: 0.0, grounded: false, contact: DVec3::ZERO, normal: DVec3::Y,
                load: 0.0, surf: s::DIRT, spin: 0.0, slip: 0.0, steer_angle: 0.0, susp_len: spec.rest_length, submerged: 0.0,
                steering: 0.0, rotation: 0.0, delta_rotation: 0.0, is_in_contact: false,
                suspension_length: 0.0, suspension_force: 0.0, suspension_relative_velocity: 0.0,
                clipped_inv_contact_dot_suspension: 1.0,
                hit_point: DVec3::ZERO, hit_normal: DVec3::Y, connection_world: DVec3::ZERO, direction_world: DVec3::NEG_Y,
            }
        });
        let driven: [bool; 4] = std::array::from_fn(|i| match spec.drive {
            Drive::Awd => true,
            Drive::Rwd => !spec.wheels[i].front,
            Drive::Fwd => spec.wheels[i].front,
        });
        let driven_count = driven.iter().filter(|d| **d).count() as f64;
        let torque_split: [f64; 4] = std::array::from_fn(|i| match spec.drive {
            Drive::Awd => (if spec.wheels[i].front { 0.42 } else { 0.58 }) / 2.0,
            _ => (if driven[i] { 1.0 } else { 0.0 }) / driven_count,
        });
        let inertia = chassis_inertia(&spec);
        let front_z = spec.wheels.iter().filter(|w| w.front).map(|w| w.z).sum::<f64>() / 2.0;
        let mut car = Car {
            id, is_player, active: false,
            pos: DVec3::ZERO, q: DQuat::IDENTITY, vel: DVec3::ZERO, ang_vel: DVec3::ZERO,
            prev_pos: DVec3::ZERO, prev_q: DQuat::IDENTITY, rpos: DVec3::ZERO, rq: DQuat::IDENTITY,
            force: DVec3::ZERO, torque: DVec3::ZERO,
            inertia, inv_inertia: DVec3::new(1.0 / inertia.x, 1.0 / inertia.y, 1.0 / inertia.z),
            inv_inertia_world: DMat3::IDENTITY, mass: spec.mass, inv_mass: 1.0 / spec.mass, pose_dirty: true,
            r: [0.0; 9],
            steer: 0.0, steer_in: 0.0, throttle: 0.0, brake: 0.0, input: Input::default(),
            wheels, speed: 0.0, forward_speed: 0.0, rpm: 0.0, rpm_n: 0.0, gear: 1, gear_idx: 0, shift_t: 0.0,
            load: 0.0, skid: 0.0, wade: 0.0, airborne: false, air_time: 0.0, surface: s::DIRT, grounded_count: 0,
            submersion: 0.0, beta: 0.0, events: Vec::new(), flipped_time: 0.0, time: 0.0, assist: 1.0,
            driven, torque_split, hull: hull_points(&spec.box_), front_z,
            prev_vel_yaw: None, wv: 0.0, drive: 0.0,
            tyre_lat: [1.0; 4], tyre_grip: [1.0; 4], tyre_fx: [0.0; 4], tyre_brake: [false; 4], tyre_slip: [0.0; 4],
            arb_f: [0.0; 4],
            k_arb: spec.arb * spec.stiffness * spec.mass,
            fz0: spec.mass * G / 4.0,
            max_suspension_force: spec.mass * 120.0,
            surf_count: [0; 8],
            pend: Vec::with_capacity(12),
            spec,
        };
        let _ = car.driven;
        car.update_r();
        car
    }

    pub fn heading_yaw(&self) -> f64 {
        self.r[2].atan2(self.r[8])
    }
    /// Local axes in world: forward, up, left.
    pub fn axes(&self) -> (DVec3, DVec3, DVec3) {
        (
            DVec3::new(self.r[2], self.r[5], self.r[8]),
            DVec3::new(self.r[1], self.r[4], self.r[7]),
            DVec3::new(self.r[0], self.r[3], self.r[6]),
        )
    }

    pub fn set_pose(&mut self, pos: DVec3, q: DQuat) {
        self.pos = pos;
        self.q = q;
        self.pose_dirty = true;
    }

    /// Respawn: `y` overrides the ground height (JS `car.reset(x, z, heading, y)`).
    pub fn reset(&mut self, ground: &dyn Ground, x: f64, z: f64, heading: f64, y: Option<f64>) {
        let h = y.unwrap_or_else(|| ground.height_at(x as f32, z as f32) as f64);
        self.pos = DVec3::new(x, h - self.spec.box_.min_y + self.spec.rest_length * 0.6 + 0.35, z);
        self.q = DQuat::from_axis_angle(DVec3::Y, heading);
        self.vel = DVec3::ZERO;
        self.ang_vel = DVec3::ZERO;
        self.force = DVec3::ZERO;
        self.torque = DVec3::ZERO;
        self.prev_pos = self.pos;
        self.rpos = self.pos;
        self.prev_q = self.q;
        self.rq = self.q;
        self.steer = 0.0;
        self.steer_in = 0.0;
        self.gear_idx = 0;
        self.shift_t = 0.0;
        self.flipped_time = 0.0;
        self.beta = 0.0;
        self.prev_vel_yaw = None;
        self.wv = 0.0;
        for w in self.wheels.iter_mut() {
            w.suspension_length = self.spec.rest_length;
            w.delta_rotation = 0.0;
            if !w.rotation.is_finite() {
                w.rotation = 0.0;
            }
        }
        self.pose_dirty = true;
        self.update_r();
    }

    fn update_r(&mut self) {
        let DQuat { x, y, z, w } = self.q;
        let (x2, y2, z2) = (x + x, y + y, z + z);
        let (xx, xy, xz, yy, yz, zz) = (x * x2, x * y2, x * z2, y * y2, y * z2, z * z2);
        let (wx, wy, wz) = (w * x2, w * y2, w * z2);
        let r = &mut self.r;
        r[0] = 1.0 - (yy + zz); r[1] = xy - wz; r[2] = xz + wy;
        r[3] = xy + wz; r[4] = 1.0 - (xx + zz); r[5] = yz - wx;
        r[6] = xz - wy; r[7] = yz + wx; r[8] = 1.0 - (xx + yy);
        // world inverse inertia: R diag(1/I) R^T
        let m = DMat3::from_cols(
            DVec3::new(r[0], r[3], r[6]),
            DVec3::new(r[1], r[4], r[7]),
            DVec3::new(r[2], r[5], r[8]),
        );
        let d = DMat3::from_diagonal(self.inv_inertia);
        self.inv_inertia_world = m * d * m.transpose();
    }

    /// Velocity of the body point at world position `p`.
    pub fn velocity_at(&self, p: DVec3) -> DVec3 {
        self.vel + self.ang_vel.cross(p - self.pos)
    }

    fn apply_impulse(&mut self, imp: DVec3, rel: DVec3) {
        self.vel += imp * self.inv_mass;
        self.ang_vel += self.inv_inertia_world * rel.cross(imp);
    }

    /// Inverse effective mass along `n` at the body point `rel` (relative to the centre of mass).
    fn inv_mass_at_rel(&self, rel: DVec3, n: DVec3) -> f64 {
        let rxn = rel.cross(n);
        let t = self.inv_inertia_world * rxn;
        self.inv_mass + t.cross(rel).dot(n)
    }
    pub fn inv_mass_at(&self, p: DVec3, n: DVec3) -> f64 {
        self.inv_mass_at_rel(p - self.pos, n)
    }

    // ------------------------------------------------------------------ chassis vs ground
    fn hull_contact(&mut self, dt: f64, hp: DVec3, hn: DVec3, depth: f64) {
        let hv = self.velocity_at(hp);
        let vn = hv.dot(hn);
        let r = hp - self.pos;
        let k = self.inv_mass_at_rel(r, hn);
        let bias = (((depth - 0.01).max(0.0)) * 0.25 / dt).min(4.0);
        let jn = (-vn * (if vn < -2.0 { 1.2 } else { 1.0 }) + bias) / k;
        if jn <= 0.0 {
            return;
        }
        if vn < -3.0 {
            self.events.push(CarEvent::Scrape((-vn / 8.0).min(1.0)));
        }
        self.apply_impulse(hn * jn, r);
        let hv = self.velocity_at(hp);
        let vnn = hv.dot(hn);
        let ht = hv - hn * vnn;
        let vt = ht.length();
        if vt > 1e-4 {
            let ht = ht / vt;
            let kt = self.inv_mass_at_rel(r, ht);
            let jt = (vt / kt).min(0.5 * jn);
            self.apply_impulse(-ht * jt, r);
        }
    }

    fn hull_contacts(&mut self, dt: f64, ground: &dyn Ground) {
        for i in 0..self.hull.len() {
            let hp = self.pos + self.q * self.hull[i];
            let (n, h) = ground.normal_at(hp.x as f32, hp.z as f32);
            let pen = h as f64 - hp.y;
            if pen > 0.0 {
                let hn = DVec3::new(n[0] as f64, n[1] as f64, n[2] as f64);
                self.hull_contact(dt, hp, hn, pen * hn.y);
            }
        }
    }

    // ------------------------------------------------------------------ controls and forces
    /// Controls & forces: inside the world's pre-step, before the vehicle update.
    pub fn pre_step(&mut self, dt: f64, ground: &dyn Ground) {
        self.update_r();
        self.hull_contacts(dt, ground);
        let spec = self.spec;
        let (f, u, l) = self.axes();
        let inp = self.input;
        let speed_f = self.vel.dot(f);
        self.forward_speed = speed_f;
        let hspeed = self.vel.x.hypot(self.vel.z);
        self.speed = hspeed;

        // body slip angle (velocity direction vs heading; + = sliding toward the car's left)
        let v_left = self.vel.dot(l);
        let beta = if hspeed > 3.0 { v_left.atan2(speed_f.abs().max(0.5)) } else { 0.0 };
        self.beta = beta;
        let vel_yaw = self.vel.x.atan2(self.vel.z);
        let wv_raw = match self.prev_vel_yaw {
            Some(p) if hspeed >= 3.0 => {
                let d = vel_yaw - p;
                d.sin().atan2(d.cos()) / dt
            }
            _ => 0.0,
        };
        self.prev_vel_yaw = if hspeed < 3.0 { None } else { Some(vel_yaw) };
        self.wv += (wv_raw - self.wv) * (dt * 25.0).min(1.0);

        // steering (see vehicle.js for the reasoning)
        let st = spec.steer;
        let r_in = st.rate * dt * (if inp.steer.abs() < self.steer_in.abs() { 1.6 } else { 1.0 });
        self.steer_in += clamp(inp.steer - self.steer_in, -r_in, r_in);
        let yaw_rate = self.ang_vel.dot(u);
        let v_left_f = v_left + yaw_rate * self.front_z * ty::YAW_FOLLOW;
        let theta_f = if speed_f > 0.5 { v_left_f.atan2(speed_f) } else { 0.0 };
        let ap_f = ty::PEAK + 0.09 * LOOSE[self.surface as usize];
        let w_slip = ((speed_f - 2.0) / 3.0).max(0.0).min(1.0);
        let geo = self.steer_in * st.max * (if speed_f < -1.0 { (1.0 - (-speed_f - 1.0) / 12.0).max(0.5) } else { 1.0 });
        let follow = self.steer_in.abs().max(((beta.abs() - 0.07) / 0.13).max(0.0).min(1.0));
        let slip_steer = theta_f * follow + self.steer_in * ap_f * ty::BITE;
        let w_s = if inp.handbrake { w_slip * 0.25 } else { w_slip };
        self.steer = clamp(geo + (slip_steer - geo) * w_s, -st.max, st.max);
        for i in 0..4 {
            if spec.wheels[i].front {
                self.wheels[i].steering = self.steer;
            }
        }

        // throttle / brake / reverse
        let grounded0 = self.wheels.iter().filter(|w| w.is_in_contact).count();
        let thr = inp.throttle;
        let mut brake = 0.0;
        let mut drive = 0.0;
        if thr > 0.02 {
            if speed_f < -0.6 { brake = thr } else { drive = thr }
        } else if thr < -0.02 {
            if speed_f > 0.6 { brake = -thr } else { drive = thr }
        }
        if drive == 0.0 && inp.brake > 0.0 {
            brake = brake.max(inp.brake.min(1.0));
        }
        self.drive = drive;
        self.throttle = thr;
        self.brake = brake;
        // engine and gearbox
        let mut engine_f = 0.0;
        let gt = spec.gears;
        let v_w = speed_f.max(0.0);
        if self.shift_t > 0.0 {
            self.shift_t -= dt;
        }
        let mut rpm_n = v_w / (gt[self.gear_idx] * spec.top_speed);
        if self.shift_t <= 0.0 {
            if rpm_n > 0.96 && self.gear_idx < gt.len() - 1 && drive > 0.0 {
                self.gear_idx += 1;
                self.shift_t = 0.2;
            } else if self.gear_idx > 0
                && v_w / (gt[self.gear_idx - 1] * spec.top_speed) < 0.8
                && (rpm_n < 0.5 || brake > 0.0 || drive <= 0.0)
            {
                self.gear_idx -= 1;
                self.shift_t = 0.12;
            }
            rpm_n = v_w / (gt[self.gear_idx] * spec.top_speed);
        }
        let ratio = gt[0] / gt[self.gear_idx];
        self.rpm_n = rpm_n;
        if drive > 0.0 {
            let r = rpm_n.max(0.3); // clutch slips below
            let t = if r < 0.65 { 0.72 + (0.28 * (r - 0.3)) / 0.35 } else { 1.0 - (0.2 * (r - 0.65)) / 0.35 };
            engine_f = if self.shift_t > 0.0 || rpm_n >= 1.02 { 0.0 } else { drive * spec.engine_force * ratio * t };
        } else if drive < 0.0 {
            let k = (1.0 - ((-speed_f).max(0.0) / spec.reverse_speed).powi(2)).max(0.0);
            engine_f = drive * spec.engine_force * 0.55 * k;
        } else if speed_f > 1.5 && self.shift_t <= 0.0 && grounded0 >= 2 {
            engine_f = -spec.engine_brake * spec.engine_force * ratio * (0.25 + rpm_n).min(1.0);
        } else if speed_f < -0.3 && grounded0 >= 2 {
            // rolling back in reverse gear with the pedal released: the engine holds it back too
            engine_f = spec.engine_brake * spec.engine_force * 1.2 * (0.3 - speed_f / spec.reverse_speed).min(1.0);
        }

        // per-wheel grip and longitudinal force, applied by tyres() inside the vehicle update
        let mut grounded = 0usize;
        let mut rr_sum = 0.0;
        for i in 0..4 {
            let wi = &self.wheels[i];
            if !wi.is_in_contact {
                continue;
            }
            grounded += 1;
            rr_sum += SURF_ROLL[wi.surf as usize] * wi.suspension_force.max(0.0);
        }
        let stop_cap = (spec.mass * speed_f.abs()) / dt;
        let brake_f = brake * spec.mass * spec.brake_decel * (grounded as f64 / 4.0);
        let resist = (brake_f + if drive == 0.0 { rr_sum } else { rr_sum * 0.5 }).min(stop_cap);
        for i in 0..4 {
            let (front, surf, in_contact, susp_f) = {
                let wi = &self.wheels[i];
                (wi.front, wi.surf as usize, wi.is_in_contact, wi.suspension_force)
            };
            let grip = SURF_GRIP[surf] * spec.grip[surf] * (if front { 1.0 } else { ty::REAR_GRIP });
            let lock_amt = if !front && inp.handbrake { (speed_f.abs() / 2.5).min(1.0) } else { 0.0 };
            let locked = lock_amt > 0.05;
            self.tyre_lat[i] = 1.0 - 0.78 * lock_amt;
            let mut fx = engine_f * self.torque_split[i] - sign(speed_f) * resist / 4.0;
            if in_contact {
                let engine_dir = engine_f * self.torque_split[i];
                let braking = fx * speed_f < 0.0 && !(engine_dir != 0.0 && sign(engine_dir) == sign(fx));
                let cap = grip * susp_f.max(0.0) * (if braking { 0.72 } else { 1.0 }) + 50.0;
                if braking && fx > cap {
                    fx = cap;
                } else if braking && fx < -cap {
                    fx = -cap;
                }
                self.tyre_brake[i] = braking;
                if locked {
                    fx = fx * (1.0 - lock_amt) - sign(speed_f) * grip * susp_f.max(0.0) * 0.7 * lock_amt;
                    self.tyre_brake[i] = true;
                }
            }
            self.tyre_grip[i] = grip;
            self.tyre_fx[i] = fx;
        }
        // parking hold
        if thr.abs() < 0.02 && speed_f.abs() < 1.2 && grounded >= 3 {
            self.vel -= f * speed_f;
            self.force += f * (spec.mass * G * f.y);
            if hspeed < 1.2 && u.y > 0.8 {
                self.vel -= l * self.vel.dot(l);
                self.force += l * (spec.mass * G * l.y);
            }
        }
        // aero drag + downforce
        self.force += self.vel * (-0.42 * hspeed);
        if spec.downforce != 0.0 && grounded > 0 {
            self.force += u * (-spec.downforce * hspeed * hspeed);
        }
        // deep snow / sand drag on the tyres
        let soft = self.wheels.iter().filter(|w| w.grounded && (w.surf == s::SNOW || w.surf == s::SAND)).count() as f64;
        if soft != 0.0 {
            let mut t = self.vel * (-soft * 0.012 * spec.mass * (1.0 / spec.grip[s::SNOW as usize]) * 0.25);
            t.y = 0.0;
            self.force += t;
        }

        // stability guard
        if grounded >= 2 && hspeed > 5.0 && !inp.handbrake {
            let r = self.ang_vel.dot(u);
            let grow = self.wv - r;
            let over = ((beta.abs() - 0.35) / 0.3).max(0.0).min(1.0);
            if over > 0.0 && grow * beta > 0.0 {
                self.torque += u * (grow * self.inertia.y * 8.0 * over * self.assist);
            }
        }

        // self-righting when stuck on the side or the roof
        let up_dot = u.y;
        if up_dot < 0.35 && hspeed < 3.0 {
            self.flipped_time += dt;
        } else {
            self.flipped_time = (self.flipped_time - dt * 2.0).max(0.0);
        }
        if self.flipped_time > 1.2 {
            let mut t = DVec3::new(-u.z, 0.0, u.x);
            if t.x.hypot(t.z) < 0.3 {
                t = f;
            }
            let t = t.normalize();
            let sc = ((self.flipped_time - 1.2) * 1.5).min(1.0);
            self.torque += t * (9.5 * spec.mass * sc);
            self.torque += self.ang_vel * (-1.3 * spec.mass * sc);
            if up_dot < 0.3 {
                self.force.y += spec.mass * G * 0.85 * sc;
            }
        }
    }

    // ------------------------------------------------------------------ RaycastVehicle
    fn update_wheel_transform_world(&mut self, i: usize) {
        let w = &mut self.wheels[i];
        w.is_in_contact = false;
        w.connection_world = self.pos + self.q * DVec3::new(w.x, w.y, w.z);
        w.direction_world = self.q * DVec3::NEG_Y;
    }

    fn cast_ray(&mut self, i: usize, rays: &dyn RayCaster) {
        self.update_wheel_transform_world(i);
        let rest = self.spec.rest_length;
        let max_travel = self.spec.max_travel;
        let (src, dir, radius) = {
            let w = &self.wheels[i];
            (w.connection_world, w.direction_world, w.radius)
        };
        let raylen = rest + radius;
        let hit = rays.cast(src, dir, raylen);
        match hit {
            Some(h) => {
                let hit_point = src + dir * h.distance;
                let vel_at = self.velocity_at(hit_point);
                let w = &mut self.wheels[i];
                w.hit_normal = h.normal;
                w.hit_point = hit_point;
                w.is_in_contact = true;
                w.suspension_length = h.distance - radius;
                let min_len = rest - max_travel;
                let max_len = rest + max_travel;
                if w.suspension_length < min_len {
                    w.suspension_length = min_len;
                }
                if w.suspension_length > max_len {
                    // cannon resets the ray result here; unreachable (ray length = rest + radius)
                    w.suspension_length = max_len;
                }
                let denominator = h.normal.dot(dir);
                let proj_vel = h.normal.dot(vel_at);
                if denominator >= -0.1 {
                    w.suspension_relative_velocity = 0.0;
                    w.clipped_inv_contact_dot_suspension = 1.0 / 0.1;
                } else {
                    let inv = -1.0 / denominator;
                    w.suspension_relative_velocity = proj_vel * inv;
                    w.clipped_inv_contact_dot_suspension = inv;
                }
            }
            None => {
                let w = &mut self.wheels[i];
                w.suspension_length = rest;
                w.suspension_relative_velocity = 0.0;
                w.hit_normal = -dir;
                w.clipped_inv_contact_dot_suspension = 1.0;
            }
        }
    }

    fn update_suspension(&mut self) {
        let spec = self.spec;
        for w in self.wheels.iter_mut() {
            if w.is_in_contact {
                let length_diff = spec.rest_length - w.suspension_length;
                let mut force = spec.stiffness * length_diff * w.clipped_inv_contact_dot_suspension;
                let rel = w.suspension_relative_velocity;
                let damping = if rel < 0.0 { spec.damping_compression } else { spec.damping_relaxation };
                force -= damping * rel;
                w.suspension_force = force * spec.mass;
                if w.suspension_force < 0.0 {
                    w.suspension_force = 0.0;
                }
            } else {
                w.suspension_force = 0.0;
            }
        }
    }

    /// `RaycastVehicle.updateVehicle` (+ our tyres in place of `updateFriction`).
    pub fn update_vehicle(&mut self, dt: f64, rays: &dyn RayCaster) {
        for i in 0..4 {
            self.update_wheel_transform_world(i);
        }
        for i in 0..4 {
            self.cast_ray(i, rays);
        }
        self.update_suspension();
        for i in 0..4 {
            let (sf, n, hp) = {
                let w = &self.wheels[i];
                (w.suspension_force.min(self.max_suspension_force), w.hit_normal, w.hit_point)
            };
            let rel = hp - self.pos;
            self.apply_impulse(n * (sf * dt), rel);
        }
        self.tyres(dt);
        // wheel rotation
        let (f, _, _) = self.axes();
        for i in 0..4 {
            let vel = self.velocity_at(self.wheels[i].connection_world);
            let w = &mut self.wheels[i];
            if w.is_in_contact {
                let proj = f.dot(w.hit_normal);
                let fwd = f - w.hit_normal * proj;
                let proj2 = fwd.dot(vel);
                w.delta_rotation = -1.0 * proj2 * dt / w.radius;
            }
            // (engineForce and brake of the wheel infos are always 0 here: no custom sliding
            // rotation, no wheel lock)
            w.rotation += w.delta_rotation;
            w.delta_rotation *= 0.99;
        }
    }

    // ------------------------------------------------------------------ tyres
    fn tyres(&mut self, dt: f64) {
        self.update_r();
        let spec = self.spec;
        let (f, u, l) = self.axes();
        let mut n_pend = 0usize;
        self.pend.clear();
        // anti-roll bars (front pair 0/1, rear pair 2/3)
        for p in [0usize, 2] {
            self.arb_f[p] = 0.0;
            self.arb_f[p + 1] = 0.0;
            let (a, b) = (&self.wheels[p], &self.wheels[p + 1]);
            if !a.is_in_contact || !b.is_in_contact {
                continue;
            }
            let k = self.k_arb * (if p == 0 { ty::ARB_FRONT } else { ty::ARB_REAR });
            let lim = spec.mass * G * 0.3;
            let fa = clamp(k * (b.suspension_length - a.suspension_length), -lim, lim);
            let (ra, rb) = (a.connection_world - self.pos, b.connection_world - self.pos);
            self.arb_f[p] = fa;
            self.arb_f[p + 1] = -fa;
            self.pend.push((u * (fa * dt), ra));
            self.pend.push((u * (-fa * dt), rb));
            n_pend += 2;
        }
        let _ = n_pend;
        for i in 0..4 {
            self.tyre_slip[i] = 0.0;
            let (in_contact, front, surf, steering, susp_f, n, pt, rollinf) = {
                let wi = &self.wheels[i];
                (wi.is_in_contact, wi.front, wi.surf as usize, wi.steering, wi.suspension_force, wi.hit_normal, wi.hit_point, spec.roll_influence)
            };
            if !in_contact {
                continue;
            }
            let (sn, c) = steering.sin_cos();
            let mut fw = DVec3::new(f.x * c + l.x * sn, f.y * c + l.y * sn, f.z * c + l.z * sn);
            let fnn = fw.dot(n);
            fw = (fw - n * fnn).normalize();
            let lw = n.cross(fw);
            let mut rp = pt - self.pos;
            let vc = self.ang_vel.cross(rp) + self.vel;
            let vx = vc.dot(fw);
            let vy = vc.dot(lw);
            let fz = (susp_f + self.arb_f[i]).max(0.0).min(spec.mass * G * 1.6);
            let cap = self.tyre_grip[i] * fz * (1.0 - 0.12 * (fz / self.fz0 - 1.0)).min(1.12).max(0.8);
            let loose = LOOSE[surf];
            if cap < 1.0 {
                continue;
            }
            let ap = ty::PEAK + 0.09 * loose;
            let a = vy.abs().atan2(vx.abs().max(1.5));
            let slide = ty::SLIDE - 0.12 * loose;
            let g = if a < ap {
                ((a / ap) * std::f64::consts::PI * 0.5).sin()
            } else {
                1.0 - (1.0 - slide) * ((a - ap) / 0.4).min(1.0)
            };
            let cap_l = cap * self.tyre_lat[i];
            let uu = if a >= ap { 1.0 } else { g };
            let share = (ty::TC_FLOOR.max(1.0 - uu * uu)).sqrt();
            let braking_t = self.tyre_brake[i];
            let fx_cap = cap * (if braking_t { share.max(0.55) } else { share });
            let mut fx = self.tyre_fx[i];
            let mut spin = 0.0;
            if fx.abs() > fx_cap {
                if !braking_t {
                    spin = ((fx.abs() - fx_cap) / (fx_cap + 1.0)).min(1.0);
                }
                fx = sign(fx) * fx_cap * (if braking_t { 1.0 } else { 0.92 });
            }
            let mut jy = -sign(vy) * cap_l * g * dt;
            let ky = self.inv_mass_at(pt, lw);
            let jy_stop = (vy.abs() / ky) * 0.5;
            if jy.abs() > jy_stop {
                jy = sign(jy) * jy_stop;
            }
            let mut jx = fx * dt;
            if braking_t {
                let jx_stop = (vx.abs() / self.inv_mass_at(pt, fw)) * 0.5;
                if jx.abs() > jx_stop {
                    jx = sign(jx) * jx_stop;
                }
            }
            let h0 = rp.dot(u);
            let mut up = h0 * ty::ANTI_PITCH;
            rp -= u * up;
            self.pend.push((fw * jx, rp));
            up = h0 * (1.0 - rollinf) - up;
            rp -= u * up;
            self.pend.push((lw * jy, rp));
            let hb_rear = self.input.handbrake && !front && self.forward_speed.abs() > 2.0;
            self.tyre_slip[i] = (spin * 0.3)
                .max(if a > ap * 0.75 { ((a - ap * 0.75) / 0.3).min(1.0) } else { 0.0 })
                .max(if hb_rear { 0.7 } else { 0.0 });
        }
        for k in 0..self.pend.len() {
            let (j, p) = self.pend[k];
            self.apply_impulse(j, p);
        }
    }

    // ------------------------------------------------------------------ velocity integration
    /// Velocity damping, as cannon applies it after the solver (`v *= (1-d)^dt`).
    pub fn damp(&mut self, dt: f64) {
        self.vel *= (1.0f64 - 0.004).powf(dt);
        self.ang_vel *= (1.0f64 - 0.04).powf(dt);
    }

    /// `Body.integrate` velocity part: gravity and the accumulated forces/torques; clears them.
    /// (Position and orientation are integrated by rapier.)
    pub fn integrate_velocity(&mut self, dt: f64) {
        self.force.y += self.mass * -G;
        let imdt = self.inv_mass * dt;
        self.vel += self.force * imdt;
        self.ang_vel += (self.inv_inertia_world * self.torque) * dt;
        self.force = DVec3::ZERO;
        self.torque = DVec3::ZERO;
    }

    // ------------------------------------------------------------------ after the step
    /// Wheel telemetry for visuals, audio, AI.
    pub fn post_step(&mut self, dt: f64, ground: &dyn Ground) {
        self.update_r();
        self.time += dt;
        let spec = self.spec;
        let mut grounded = 0usize;
        let mut slip_sum = 0.0;
        self.surf_count = [0; 8];
        for i in 0..4 {
            let slip_i = self.tyre_slip[i];
            let w = &mut self.wheels[i];
            w.grounded = w.is_in_contact;
            w.susp_len = spec.rest_length.min(w.suspension_length.max(0.0));
            w.compression = spec.rest_length - w.susp_len;
            w.steer_angle = w.steering;
            w.spin = -w.rotation;
            w.load = w.suspension_force.max(0.0);
            w.slip = if w.grounded { slip_i } else { 0.0 };
            if w.grounded {
                grounded += 1;
                w.contact = w.hit_point;
                w.normal = w.hit_normal;
                w.surf = ground.surface_at(w.contact.x as f32, w.contact.z as f32).min(7);
                self.surf_count[w.surf as usize] += 1;
                slip_sum += (w.slip * 1.5).min(1.0);
            }
        }
        let was_air = self.airborne;
        self.grounded_count = grounded;
        self.airborne = grounded == 0;
        if self.airborne {
            self.air_time += dt;
        } else {
            if was_air && self.air_time > 0.25 {
                self.events.push(CarEvent::Land((self.air_time * 0.8).min(1.0)));
            }
            self.air_time = 0.0;
        }
        let mut best = 0usize;
        for sf in 1..8 {
            if self.surf_count[sf] > self.surf_count[best] {
                best = sf;
            }
        }
        if grounded > 0 {
            self.surface = best as u8;
        }
        self.skid = if grounded > 0 { slip_sum / grounded as f64 } else { 0.0 };
        self.load = (self.drive.abs() * (if grounded > 0 { 1.0 } else { 0.4 })).min(1.0);
        // engine speed for the sound and the HUD
        let rpm_t = if self.forward_speed < -0.5 {
            0.25 + (-self.forward_speed / 12.0).min(0.6)
        } else {
            0.16 + 0.84 * self.rpm_n.min(1.02)
        };
        let free = if grounded == 0 || self.skid > 0.25 { self.drive.abs() * (0.55 + 0.4 * self.skid) } else { 0.0 };
        self.rpm += ((free + 0.16).max(rpm_t).min(1.0) - self.rpm) * (dt * (if self.shift_t > 0.0 { 14.0 } else { 8.0 })).min(1.0);
        self.gear = self.gear_idx + 1;
        let p = self.pos;
        let v = self.vel;
        if !(p.x + p.y + p.z + v.x + v.y + v.z + self.q.w).is_finite() {
            self.events.push(CarEvent::Nan);
        }
    }

    /// Per-wheel debug of the last tyre step: (grip, fx, slip).
    pub fn tyre_debug(&self) -> ([f64; 4], [f64; 4], [f64; 4]) {
        (self.tyre_grip, self.tyre_fx, self.tyre_slip)
    }

    /// Interpolated render pose (as f32), between the previous and the current physics step.
    pub fn render_pose(&self) -> (glam::Vec3, glam::Quat) {
        (self.rpos.as_vec3(), self.rq.as_quat())
    }

    /// Wheel `i` world pose for the renderer: (hub position, orientation with steering + spin).
    pub fn wheel_pose(&self, i: usize) -> (DVec3, DQuat) {
        let w = &self.wheels[i];
        let up = DVec3::Y; // directionLocal * -1
        let right = DVec3::NEG_X; // axleLocal
        let steer_q = DQuat::from_axis_angle(up, w.steering);
        let rot_q = DQuat::from_axis_angle(right, w.rotation);
        let q = (self.q * steer_q * rot_q).normalize();
        let p = w.connection_world + w.direction_world * w.suspension_length;
        (p, q)
    }
}
