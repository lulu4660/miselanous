//! The physics world of the open map (rapier3d), ported from `../hors-piste/src/physics.js`:
//! heightfield terrain, static scenery streamed around the cars, any number of vehicles
//! (player + traffic), fixed 60 Hz step with interpolation, and the event list for sound/fx.
//!
//! How the pieces map to the cannon original:
//! - the chassis is a rapier dynamic body with two zero-density cuboids and explicit mass
//!   properties (inertia of the chassis AABB times `inertiaMul`, as cannon computes it); it
//!   collides with other cars and the static scenery, never with the terrain (the JS masks the
//!   ground out: chassis-vs-ground is analytic, in `vehicle.rs`);
//! - the terrain collider is only used by the wheel rays;
//! - per step, in cannon's order: damping, `car.pre_step`, suspension + tyres, then the
//!   velocity update (gravity + forces) are done on our side, the result is handed to rapier
//!   which solves the car-car / car-static contacts and integrates the pose;
//! - gravity, damping and sleeping are off in rapier (we apply cannon's formulas ourselves).

use crate::ground::Ground;
use crate::vehicle::{Car, CarEvent, RayCaster, RayHit};
use crate::vehicles::VehicleSpec;
use glam::{DQuat, DVec3, Quat, Vec3};
use rapier3d::math::{Pose, Vector};
use rapier3d::prelude::*;
use std::collections::HashMap;
use std::sync::{Arc, Mutex};

/// Fixed physics step (60 Hz).
pub const STEP: f64 = 1.0 / 60.0;
/// Largest frame time fed to the accumulator (like `Math.min(frameDt, 0.1)`).
pub const MAX_FRAME: f64 = 0.1;
/// Maximum number of fixed steps per `update` (cannon's `maxSubSteps`).
pub const MAX_SUBSTEPS: usize = 6;
const GRID: f64 = 40.0;
const GRAVITY_STEP_ITERS: usize = 8;

pub type CarId = usize;

const GROUP_TERRAIN: Group = Group::GROUP_1;
const GROUP_CAR: Group = Group::GROUP_2;
const GROUP_STATIC: Group = Group::GROUP_3;
const GROUP_RAY: Group = Group::GROUP_4;

/// The terrain samples the heightfield is built from (`map.N`, `cell`, `half`, `heights`):
/// `(n+1)^2` heights, `heights[j*(n+1)+i]` at `x = -half + i*cell`, `z = -half + j*cell`.
#[derive(Clone, Debug)]
pub struct TerrainGrid {
    pub n: usize,
    pub cell: f64,
    pub half: f64,
    pub heights: Vec<f32>,
}

impl TerrainGrid {
    pub fn new(n: usize, cell: f64, half: f64, heights: Vec<f32>) -> Self {
        assert_eq!(heights.len(), (n + 1) * (n + 1), "heights must hold (n+1)^2 samples");
        TerrainGrid { n, cell, half, heights }
    }
    /// Number of vertices per side.
    pub fn v(&self) -> usize {
        self.n + 1
    }
    /// Sample a `Ground` at the grid vertices.
    pub fn from_ground(ground: &dyn Ground, n: usize, size: f64) -> Self {
        let cell = size / n as f64;
        let half = size / 2.0;
        let v = n + 1;
        let mut heights = vec![0.0f32; v * v];
        for j in 0..v {
            for i in 0..v {
                heights[j * v + i] = ground.height_at((-half + i as f64 * cell) as f32, (-half + j as f64 * cell) as f32);
            }
        }
        TerrainGrid { n, cell, half, heights }
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum ObstacleKind {
    Wood,
    Rock,
}
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum ObstacleShape {
    Cylinder,
    Sphere,
}

/// Static scenery obstacle (tree trunk, cactus, rock, outcrop), streamed in/out around the cars.
#[derive(Clone, Copy, Debug)]
pub struct Obstacle {
    pub x: f32,
    pub z: f32,
    pub r: f32,
    pub y0: f32,
    pub y1: f32,
    pub kind: ObstacleKind,
    pub shape: ObstacleShape,
}

/// Physics events for sound / fx (`phys.events` of the JS).
#[derive(Clone, Copy, Debug, PartialEq)]
pub enum PhysEvent {
    CarCar { car: CarId, other: CarId, intensity: f64 },
    Obstacle { car: CarId, kind: ObstacleKind, intensity: f64 },
    Scrape { car: CarId, intensity: f64 },
    Land { car: CarId, intensity: f64 },
    Nan { car: CarId },
}

struct StaticSlot {
    o: Obstacle,
    body: Option<RigidBodyHandle>,
}

struct CarHandles {
    body: RigidBodyHandle,
    colliders: Vec<ColliderHandle>,
}

#[derive(Clone, Copy)]
struct RawContact {
    started: bool,
    h1: ColliderHandle,
    h2: ColliderHandle,
    /// Impact velocity along the contact normal (pre-solve), only for `started`.
    iv: f64,
}

#[derive(Default)]
struct Collector(Mutex<Vec<RawContact>>);

impl EventHandler for Collector {
    fn handle_collision_event(
        &self,
        bodies: &RigidBodySet,
        colliders: &ColliderSet,
        event: CollisionEvent,
        pair: Option<&ContactPair>,
    ) {
        let (started, h1, h2) = match event {
            CollisionEvent::Started(a, b, _) => (true, a, b),
            CollisionEvent::Stopped(a, b, _) => (false, a, b),
        };
        let mut iv = 0.0;
        if started {
            // relative velocity of the two bodies along the contact normal, at the first contact
            // point, with the velocities as they stand before the solver (cannon's
            // `getImpactVelocityAlongNormal`)
            if let (Some(pair), Some(c1), Some(c2)) = (pair, colliders.get(h1), colliders.get(h2)) {
                if let Some((m, c)) = pair.find_deepest_contact() {
                    let n = c1.position().rotation * m.local_n1;
                    let p = c1.position() * c.local_p1;
                    let vel_at = |ch: &Collider| -> glam::Vec3 {
                        match ch.parent().and_then(|b| bodies.get(b)) {
                            Some(b) => b.velocity_at_point(p),
                            None => glam::Vec3::ZERO,
                        }
                    };
                    iv = ((vel_at(c1) - vel_at(c2)).dot(n)).abs() as f64;
                }
            }
        }
        self.0.lock().unwrap().push(RawContact { started, h1, h2, iv });
    }
    fn handle_contact_force_event(&self, _: Real, _: &RigidBodySet, _: &ColliderSet, _: &ContactPair, _: Real) {}
    fn handle_soft_body_tear_event(&self, _: &SoftBodySet, _: &SoftBodyTearEvent) {}
}

struct Rays<'a> {
    qp: QueryPipeline<'a>,
}
impl RayCaster for Rays<'_> {
    fn cast(&self, from: DVec3, dir: DVec3, max_len: f64) -> Option<RayHit> {
        let ray = Ray::new(Vector::new(from.x as f32, from.y as f32, from.z as f32), Vector::new(dir.x as f32, dir.y as f32, dir.z as f32));
        self.qp.cast_ray_and_get_normal(&ray, max_len as f32, false).map(|(_, h)| RayHit {
            distance: h.time_of_impact as f64,
            normal: DVec3::new(h.normal.x as f64, h.normal.y as f64, h.normal.z as f64),
        })
    }
}

const UD_CAR: u128 = 1 << 100;
const UD_STATIC: u128 = 2 << 100;
const UD_MASK: u128 = (1 << 100) - 1;

fn v3(v: DVec3) -> Vector {
    Vector::new(v.x as f32, v.y as f32, v.z as f32)
}
fn d3(v: Vector) -> DVec3 {
    DVec3::new(v.x as f64, v.y as f64, v.z as f64)
}

pub struct Physics {
    ground: Arc<dyn Ground + Send + Sync>,
    pub grid: TerrainGrid,

    bodies: RigidBodySet,
    colliders: ColliderSet,
    islands: IslandManager,
    broad_phase: BroadPhaseBvh,
    narrow_phase: NarrowPhase,
    impulse_joints: ImpulseJointSet,
    multibody_joints: MultibodyJointSet,
    soft_bodies: SoftBodySet,
    ccd: CCDSolver,
    pipeline: PhysicsPipeline,
    params: IntegrationParameters,
    collector: Collector,
    terrain: ColliderHandle,

    pub cars: Vec<Car>,
    handles: Vec<CarHandles>,
    statics: Vec<StaticSlot>,
    grid_map: HashMap<(i32, i32), Vec<usize>>,
    stream_t: f64,
    /// Number of cars currently touching, per (car, other) body pair.
    touching: HashMap<(usize, usize), u32>,

    /// Events raised since the last drain.
    pub events: Vec<PhysEvent>,
    accumulator: f64,
    /// Simulated time (s).
    pub time: f64,
    pub steps: u64,
}

impl Physics {
    /// A world over the terrain `grid`; `ground` answers the analytic queries (hull contacts,
    /// surface under a wheel) and must describe the same surface as the grid.
    pub fn new(grid: TerrainGrid, ground: Arc<dyn Ground + Send + Sync>) -> Physics {
        let mut params = IntegrationParameters::default();
        params.dt = STEP as f32;
        params.num_solver_iterations = GRAVITY_STEP_ITERS;
        let mut bodies = RigidBodySet::new();
        let mut colliders = ColliderSet::new();

        // --- heightfield, same triangulation as the render mesh: (i,j)->(i+1,j+1) diagonal.
        // rapier's heightfield has rows along local z, columns along local x and cuts the anti
        // diagonal of its (row, col) grid; turned a quarter turn about y (world x = local z,
        // world z = -local x) that cut becomes the world's (i,j)->(i+1,j+1) diagonal.
        let v = grid.v();
        let mut data = vec![0.0f32; v * v];
        // Array2 is column-major: data[row + col * nrows]; row = i (world x index), col = n - j
        for row in 0..v {
            for col in 0..v {
                data[row + col * v] = grid.heights[(grid.n - col) * v + row];
            }
        }
        let size = (grid.n as f64 * grid.cell) as f32;
        let hf = ColliderBuilder::heightfield(Array2::new(v, v, data), Vector::new(size, 1.0, size))
            .position(Pose::from_parts(Vector::ZERO, Quat::from_rotation_y(std::f32::consts::FRAC_PI_2)))
            .collision_groups(InteractionGroups::new(GROUP_TERRAIN, GROUP_RAY, InteractionTestMode::And))
            .friction(0.4)
            .restitution(0.1)
            .build();
        let ground_body = bodies.insert(RigidBodyBuilder::fixed());
        let terrain = colliders.insert_with_parent(hf, ground_body, &mut bodies);

        let mut p = Physics {
            ground, grid,
            bodies, colliders,
            islands: IslandManager::new(),
            broad_phase: BroadPhaseBvh::new(),
            narrow_phase: NarrowPhase::new(),
            impulse_joints: ImpulseJointSet::new(),
            multibody_joints: MultibodyJointSet::new(),
            soft_bodies: SoftBodySet::new(),
            ccd: CCDSolver::new(),
            pipeline: PhysicsPipeline::new(),
            params,
            collector: Collector::default(),
            terrain,
            cars: Vec::new(), handles: Vec::new(),
            statics: Vec::new(), grid_map: HashMap::new(), stream_t: 0.0,
            touching: HashMap::new(),
            events: Vec::new(), accumulator: 0.0, time: 0.0, steps: 0,
        };
        // one empty pipeline pass so the terrain is in the broad-phase BVH the rays use
        p.rapier_step();
        p
    }

    pub fn ground(&self) -> &dyn Ground {
        &*self.ground
    }

    fn rapier_step(&mut self) {
        self.pipeline.step(
            Vector::ZERO,
            &self.params,
            &mut self.islands,
            &mut self.broad_phase,
            &mut self.narrow_phase,
            &mut self.bodies,
            &mut self.colliders,
            &mut self.impulse_joints,
            &mut self.multibody_joints,
            &mut self.soft_bodies,
            &mut self.ccd,
            &(),
            &self.collector,
        );
    }

    // ------------------------------------------------------------------ vehicles
    /// Add a vehicle (active at once); position it with `reset_car`.
    pub fn add_vehicle(&mut self, spec: &VehicleSpec, player: bool) -> CarId {
        let id = self.cars.len();
        let mut car = Car::new(*spec, id, player);
        car.active = true;
        let inertia = crate::vehicle::chassis_inertia(spec);
        let mp = MassProperties::with_principal_inertia_frame(
            Vector::ZERO,
            spec.mass as f32,
            Vector::new(inertia.x as f32, inertia.y as f32, inertia.z as f32),
            Quat::IDENTITY,
        );
        let body = self.bodies.insert(
            RigidBodyBuilder::dynamic()
                .additional_mass_properties(mp)
                .gravity_scale(0.0)
                .linear_damping(0.0)
                .angular_damping(0.0)
                .can_sleep(false),
        );
        let mut hs = Vec::new();
        for c in &spec.chassis {
            let col = ColliderBuilder::cuboid(c.half[0] as f32, c.half[1] as f32, c.half[2] as f32)
                .translation(Vector::new(c.offset[0] as f32, c.offset[1] as f32, c.offset[2] as f32))
                .density(0.0)
                .friction(0.25)
                .restitution(0.15)
                .collision_groups(InteractionGroups::new(GROUP_CAR, GROUP_CAR | GROUP_STATIC, InteractionTestMode::And))
                .active_events(ActiveEvents::COLLISION_EVENTS)
                .user_data(UD_CAR | id as u128)
                .build();
            hs.push(self.colliders.insert_with_parent(col, body, &mut self.bodies));
        }
        self.handles.push(CarHandles { body, colliders: hs });
        self.cars.push(car);
        self.push_pose(id);
        id
    }

    pub fn car(&self, id: CarId) -> &Car {
        &self.cars[id]
    }
    /// Mutable access (inputs, `assist`, ...). After changing `pos`/`q` call `Car::set_pose`;
    /// velocities are re-read at every step.
    pub fn car_mut(&mut self, id: CarId) -> &mut Car {
        &mut self.cars[id]
    }

    /// Put a car on the rails of physics again / take it out of the world (traffic far away).
    pub fn set_active(&mut self, id: CarId, active: bool) {
        if self.cars[id].active == active {
            return;
        }
        self.cars[id].active = active;
        let b = &mut self.bodies[self.handles[id].body];
        b.set_enabled(active);
        if active {
            self.push_pose(id);
        }
    }

    fn push_pose(&mut self, id: CarId) {
        let car = &mut self.cars[id];
        let b = &mut self.bodies[self.handles[id].body];
        b.set_position(Pose::from_parts(v3(car.pos), car.q.as_quat()), true);
        b.set_linvel(v3(car.vel), true);
        b.set_angvel(v3(car.ang_vel), true);
        car.pose_dirty = false;
    }

    /// Reset onto a free spot (never inside a trunk, rock or structure).
    pub fn reset_car(&mut self, id: CarId, x: f64, z: f64, heading: f64) {
        let blocked = |px: f64, pz: f64| self.statics.iter().any(|s| (s.o.x as f64 - px).powi(2) + (s.o.z as f64 - pz).powi(2) < (s.o.r as f64 + 2.6).powi(2));
        let (mut bx, mut bz) = (x, z);
        if blocked(x, z) {
            'search: for ring in 1..=12 {
                for k in 0..12 {
                    let a = (k as f64 / 12.0) * std::f64::consts::PI * 2.0;
                    let d = ring as f64 * 1.5;
                    let (cx, cz) = (x + a.sin() * d, z + a.cos() * d);
                    if !blocked(cx, cz) {
                        bx = cx;
                        bz = cz;
                        break 'search;
                    }
                }
            }
        }
        let ground = self.ground.clone();
        self.cars[id].reset(&*ground, bx, bz, heading, None);
        self.push_pose(id);
        self.stream_statics(true, STEP);
    }

    // ------------------------------------------------------------------ static scenery
    /// Register a static obstacle (not in the collider set until a car is near).
    pub fn add_obstacle(&mut self, o: Obstacle) -> usize {
        let idx = self.statics.len();
        self.statics.push(StaticSlot { o, body: None });
        let key = ((o.x as f64 / GRID).floor() as i32, (o.z as f64 / GRID).floor() as i32);
        self.grid_map.entry(key).or_default().push(idx);
        idx
    }

    fn make_static_body(&mut self, idx: usize) {
        let o = self.statics[idx].o;
        let h = (o.y1 - o.y0).max(0.5);
        let (shape, y) = match o.shape {
            ObstacleShape::Sphere => (ColliderBuilder::ball(o.r), o.y1 - o.r * 0.55),
            ObstacleShape::Cylinder => (ColliderBuilder::cylinder(h / 2.0, o.r), (o.y0 + o.y1) / 2.0),
        };
        let body = self.bodies.insert(RigidBodyBuilder::fixed().translation(Vector::new(o.x, y, o.z)));
        let col = shape
            .friction(0.25)
            // car-static restitution is the average of the two colliders': 0.15 / 0.01 -> 0.08
            .restitution(0.01)
            .collision_groups(InteractionGroups::new(GROUP_STATIC, GROUP_CAR | GROUP_RAY, InteractionTestMode::And))
            .user_data(UD_STATIC | idx as u128)
            .build();
        self.colliders.insert_with_parent(col, body, &mut self.bodies);
        self.statics[idx].body = Some(body);
    }

    fn drop_static_body(&mut self, idx: usize) {
        if let Some(b) = self.statics[idx].body.take() {
            self.bodies.remove(
                b,
                &mut self.islands,
                &mut self.colliders,
                &mut self.impulse_joints,
                &mut self.multibody_joints,
                &mut self.soft_bodies,
                true,
            );
        }
    }

    /// Stream statics around the active cars (never called from inside a step).
    fn stream_statics(&mut self, force: bool, dt: f64) {
        self.stream_t -= dt;
        if self.stream_t > 0.0 && !force {
            return;
        }
        self.stream_t = 0.25;
        let mut near = vec![false; self.statics.len()];
        for car in &self.cars {
            if !car.active {
                continue;
            }
            let gx = (car.pos.x / GRID).floor() as i32;
            let gz = (car.pos.z / GRID).floor() as i32;
            for dx in -2..=2 {
                for dz in -2..=2 {
                    if let Some(list) = self.grid_map.get(&(gx + dx, gz + dz)) {
                        for &i in list {
                            near[i] = true;
                        }
                    }
                }
            }
        }
        for i in 0..self.statics.len() {
            if near[i] {
                if self.statics[i].body.is_none() {
                    self.make_static_body(i);
                }
            } else if self.statics[i].body.is_some() {
                self.drop_static_body(i);
            }
        }
    }

    /// Stream the statics now (after a teleport).
    pub fn stream_now(&mut self) {
        self.stream_statics(true, STEP);
    }

    /// Number of static obstacles currently in the collider set.
    pub fn streamed_statics(&self) -> usize {
        self.statics.iter().filter(|s| s.body.is_some()).count()
    }

    // ------------------------------------------------------------------ stepping
    /// Advance by a frame time: fixed 1/60 s steps from an accumulator (at most 6 per call, the
    /// frame time capped at 0.1 s), then refresh the interpolated poses. Returns the number of
    /// fixed steps taken.
    pub fn update(&mut self, frame_dt: f64) -> usize {
        let frame = frame_dt.min(MAX_FRAME);
        self.accumulator += frame;
        let mut n = 0;
        while self.accumulator >= STEP && n < MAX_SUBSTEPS {
            self.step_once();
            self.accumulator -= STEP;
            n += 1;
        }
        self.accumulator %= STEP;
        let t = self.accumulator / STEP;
        for car in &mut self.cars {
            car.rpos = car.prev_pos.lerp(car.pos, t);
            car.rq = car.prev_q.slerp(car.q, t).normalize();
        }
        self.stream_statics(false, frame);
        n
    }

    /// One fixed step.
    fn step_once(&mut self) {
        let dt = STEP;
        let ground = self.ground.clone();
        // 1. controls, suspension, tyres, velocity update, per car (cannon: after the solver and
        //    the damping, inside the preStep event)
        {
            let qp = self.broad_phase.as_query_pipeline(
                self.narrow_phase.query_dispatcher(),
                &self.bodies,
                &self.colliders,
                QueryFilter::default().groups(InteractionGroups::new(GROUP_RAY, GROUP_TERRAIN | GROUP_STATIC, InteractionTestMode::And)),
            );
            let rays = Rays { qp };
            for (id, car) in self.cars.iter_mut().enumerate() {
                if !car.active {
                    continue;
                }
                car.prev_pos = car.pos;
                car.prev_q = car.q;
                car.damp(dt);
                car.pre_step(dt, &*ground);
                car.update_vehicle(dt, &rays);
                car.integrate_velocity(dt);
                let _ = id;
            }
        }
        for id in 0..self.cars.len() {
            if !self.cars[id].active {
                continue;
            }
            if self.cars[id].pose_dirty {
                // pose changed from outside (respawn, test): push pose + velocities
                self.push_pose(id);
                // (the velocities pushed above are the pre-integration ones: redo the update)
            }
            let car = &self.cars[id];
            let b = &mut self.bodies[self.handles[id].body];
            b.set_linvel(v3(car.vel), true);
            b.set_angvel(v3(car.ang_vel), true);
        }
        // 2. contacts between cars / with the scenery, pose integration
        self.rapier_step();
        self.steps += 1;
        self.time = self.steps as f64 * STEP;
        // 3. read back, telemetry
        for id in 0..self.cars.len() {
            if !self.cars[id].active {
                continue;
            }
            let b = &self.bodies[self.handles[id].body];
            let t = b.translation();
            let r = *b.rotation();
            let car = &mut self.cars[id];
            car.pos = d3(t);
            car.q = DQuat::from_xyzw(r.x as f64, r.y as f64, r.z as f64, r.w as f64).normalize();
            car.vel = d3(b.linvel());
            car.ang_vel = d3(b.angvel());
            car.post_step(dt, &*ground);
            let evs = std::mem::take(&mut car.events);
            for e in evs {
                self.events.push(match e {
                    CarEvent::Scrape(i) => PhysEvent::Scrape { car: id, intensity: i },
                    CarEvent::Land(i) => PhysEvent::Land { car: id, intensity: i },
                    CarEvent::Nan => PhysEvent::Nan { car: id },
                });
            }
        }
        self.process_contacts();
    }

    fn process_contacts(&mut self) {
        let raw = std::mem::take(&mut *self.collector.0.lock().unwrap());
        for rc in raw {
            let kind = |h: ColliderHandle, s: &Physics| -> Option<u128> { s.colliders.get(h).map(|c| c.user_data) };
            let (u1, u2) = (kind(rc.h1, self), kind(rc.h2, self));
            let (Some(u1), Some(u2)) = (u1, u2) else { continue };
            let key = |u: u128| (u & !UD_MASK, (u & UD_MASK) as usize);
            let ((k1, i1), (k2, i2)) = (key(u1), key(u2));
            if k1 == UD_CAR && k2 == UD_CAR {
                let pair = (i1.min(i2), i1.max(i2));
                if rc.started {
                    let c = self.touching.entry(pair).or_insert(0);
                    *c += 1;
                    if *c == 1 && rc.iv > 1.5 {
                        let intensity = (rc.iv / 12.0).min(1.0);
                        self.events.push(PhysEvent::CarCar { car: i1, other: i2, intensity });
                        self.events.push(PhysEvent::CarCar { car: i2, other: i1, intensity });
                    }
                } else if let Some(c) = self.touching.get_mut(&pair) {
                    *c = c.saturating_sub(1);
                }
            } else {
                let (car, st) = if k1 == UD_CAR { (i1, i2) } else { (i2, i1) };
                let pair = (car, usize::MAX - st);
                if rc.started {
                    let c = self.touching.entry(pair).or_insert(0);
                    *c += 1;
                    if *c == 1 && rc.iv > 1.2 {
                        let kind = self.statics.get(st).map(|s| s.o.kind).unwrap_or(ObstacleKind::Rock);
                        self.events.push(PhysEvent::Obstacle { car, kind, intensity: (rc.iv / 10.0).min(1.0) });
                    }
                } else if let Some(c) = self.touching.get_mut(&pair) {
                    *c = c.saturating_sub(1);
                }
            }
        }
    }

    /// Take the events raised since the last call.
    pub fn drain_events(&mut self) -> Vec<PhysEvent> {
        std::mem::take(&mut self.events)
    }

    /// Interpolated render pose of a car (f32).
    pub fn render_pose(&self, id: CarId) -> (Vec3, Quat) {
        self.cars[id].render_pose()
    }

    /// Terrain height from the collider (ray straight down): for tests of the heightfield port.
    pub fn terrain_height_ray(&self, x: f64, z: f64) -> Option<f64> {
        let qp = self.broad_phase.as_query_pipeline(
            self.narrow_phase.query_dispatcher(),
            &self.bodies,
            &self.colliders,
            QueryFilter::default().groups(InteractionGroups::new(GROUP_RAY, GROUP_TERRAIN, InteractionTestMode::And)),
        );
        let top = 2000.0;
        Rays { qp }.cast(DVec3::new(x, top, z), DVec3::NEG_Y, 6000.0).map(|h| top - h.distance)
    }
    pub fn terrain_collider(&self) -> ColliderHandle {
        self.terrain
    }
}
