//! Vehicle catalogue, ported from `../hors-piste/src/vehicles.js`: one spec per car, read by the
//! physics (`vehicle.rs`), the 3D model, the garage and the AI. Renderer-free.
//! Body frame: origin = centre of mass, +z forward, +y up, +x left. Units: m, kg, N, m/s.
//! All numbers are `f64` (JS doubles) so the port reproduces the oracle's arithmetic.

/// Surface ids (see world.rs): grip multipliers per vehicle are indexed by these.
pub mod s {
    pub const ASPHALT: u8 = 0;
    pub const DIRT: u8 = 1;
    pub const SNOWROAD: u8 = 2;
    pub const GRASS: u8 = 3;
    pub const SAND: u8 = 4;
    pub const SNOW: u8 = 5;
    pub const ROCK: u8 = 6;
    pub const ICE: u8 = 7;
}
pub const SURF_NAMES: [&str; 8] = ["asphalt", "dirt", "snowroad", "grass", "sand", "snow", "rock", "ice"];
/// Tyre friction coefficient per surface (rally tyres; studs on the snow).
pub const SURF_GRIP: [f64; 8] = [1.15, 0.85, 0.62, 0.66, 0.6, 0.46, 0.95, 0.24];
/// Rolling resistance per surface.
pub const SURF_ROLL: [f64; 8] = [0.012, 0.03, 0.035, 0.04, 0.06, 0.08, 0.02, 0.01];
/// How loose each surface is (0 = tarmac grip, 1 = gravel/snow): rear grip deficit, power slides
/// (`LOOSE` in vehicle.js).
pub const LOOSE: [f64; 8] = [0.0, 1.0, 1.0, 0.8, 1.0, 1.0, 0.3, 1.0];

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Drive {
    Awd,
    Rwd,
    Fwd,
}

#[derive(Clone, Copy, Debug)]
pub struct WheelSpec {
    pub x: f64,
    pub y: f64,
    pub z: f64,
    pub front: bool,
    pub radius: f64,
}

/// One box of the chassis collision shape (half extents, offset from the centre of mass).
#[derive(Clone, Copy, Debug)]
pub struct ChassisBox {
    pub half: [f64; 3],
    pub offset: [f64; 3],
}

/// Visual / hull bounds of the body.
#[derive(Clone, Copy, Debug)]
pub struct BodyBox {
    pub min_x: f64,
    pub max_x: f64,
    pub min_y: f64,
    pub max_y: f64,
    pub min_z: f64,
    pub max_z: f64,
}

#[derive(Clone, Copy, Debug)]
pub struct Steer {
    pub max: f64,
    pub rate: f64,
}

#[derive(Clone, Copy, Debug)]
pub struct Stats {
    pub vitesse: f64,
    pub accel: f64,
    pub adherence: f64,
    pub tout_terrain: f64,
}

#[derive(Clone, Copy, Debug)]
pub struct Livery {
    pub primary: &'static str,
    pub secondary: &'static str,
    pub accent: &'static str,
}

#[derive(Clone, Copy, Debug)]
pub struct VehicleSpec {
    pub id: &'static str,
    pub name: &'static str,
    pub tagline: &'static str,
    pub drive: Drive,
    pub mass: f64,
    pub box_: BodyBox,
    pub chassis: [ChassisBox; 2],
    pub wheels: [WheelSpec; 4],
    pub rest_length: f64,
    pub stiffness: f64,
    pub damping_compression: f64,
    pub damping_relaxation: f64,
    pub roll_influence: f64,
    pub max_travel: f64,
    pub arb: f64,
    /// Wheel force at peak torque in 1st gear.
    pub engine_force: f64,
    pub top_speed: f64,
    /// Top speed of each gear (share of `top_speed`).
    pub gears: &'static [f64],
    pub engine_brake: f64,
    /// 0 when the JS spec has none (bison, criquet).
    pub downforce: f64,
    pub reverse_speed: f64,
    pub brake_decel: f64,
    /// AI-only grip factor (`aiGrip`), `None` when undefined in JS.
    pub ai_grip: Option<f64>,
    pub steer: Steer,
    pub grip: [f64; 8],
    pub inertia_mul: [f64; 3],
    pub stats: Stats,
    pub sound_pitch: f64,
    pub livery: Livery,
}

const fn wheels4(track: f64, front: f64, rear: f64, y: f64, r: f64, r_rear: f64) -> [WheelSpec; 4] {
    [
        WheelSpec { x: track, y, z: front, front: true, radius: r },
        WheelSpec { x: -track, y, z: front, front: true, radius: r },
        WheelSpec { x: track, y, z: rear, front: false, radius: r_rear },
        WheelSpec { x: -track, y, z: rear, front: false, radius: r_rear },
    ]
}

pub const CABRI: VehicleSpec = VehicleSpec {
    id: "cabri",
    name: "Cabri R4",
    tagline: "Petite rallye 4×4, vive partout",
    drive: Drive::Awd,
    mass: 1150.0,
    box_: BodyBox { min_x: -0.9, max_x: 0.9, min_y: -0.34, max_y: 0.98, min_z: -1.98, max_z: 2.02 },
    chassis: [
        ChassisBox { half: [0.9, 0.36, 2.0], offset: [0.0, 0.0, 0.02] },
        ChassisBox { half: [0.78, 0.3, 1.1], offset: [0.0, 0.66, -0.3] },
    ],
    wheels: wheels4(0.8, 1.27, -1.22, -0.06, 0.34, 0.34),
    rest_length: 0.34,
    stiffness: 24.0,
    damping_compression: 2.6,
    damping_relaxation: 2.3,
    roll_influence: 0.4,
    max_travel: 0.3,
    arb: 0.9,
    engine_force: 9800.0,
    top_speed: 44.0,
    gears: &[0.3, 0.44, 0.58, 0.72, 0.86, 1.0],
    engine_brake: 0.16,
    downforce: 1.2,
    reverse_speed: 9.0,
    brake_decel: 12.0,
    ai_grip: Some(0.95),
    steer: Steer { max: 0.55, rate: 5.0 },
    grip: [1.0, 1.08, 1.12, 1.0, 1.05, 1.08, 1.0, 1.05],
    inertia_mul: [1.2, 1.0, 1.3],
    stats: Stats { vitesse: 0.72, accel: 0.8, adherence: 0.78, tout_terrain: 0.75 },
    sound_pitch: 1.25,
    livery: Livery { primary: "#2f7fd8", secondary: "#f0dcc4", accent: "#ffcf3d" },
};

pub const MISTRAL: VehicleSpec = VehicleSpec {
    id: "mistral",
    name: "Mistral GT",
    tagline: "Coupé propulsion, roi du bitume",
    drive: Drive::Rwd,
    mass: 1350.0,
    box_: BodyBox { min_x: -0.97, max_x: 0.97, min_y: -0.24, max_y: 0.84, min_z: -2.22, max_z: 2.28 },
    chassis: [
        ChassisBox { half: [0.97, 0.3, 2.24], offset: [0.0, 0.04, 0.03] },
        ChassisBox { half: [0.78, 0.24, 1.0], offset: [0.0, 0.58, -0.35] },
    ],
    wheels: wheels4(0.86, 1.45, -1.34, -0.04, 0.36, 0.36),
    rest_length: 0.24,
    stiffness: 38.0,
    damping_compression: 3.4,
    damping_relaxation: 3.0,
    roll_influence: 0.35,
    max_travel: 0.2,
    arb: 1.1,
    engine_force: 12500.0,
    top_speed: 56.0,
    gears: &[0.27, 0.41, 0.55, 0.7, 0.85, 1.0],
    engine_brake: 0.14,
    downforce: 3.2,
    reverse_speed: 9.0,
    brake_decel: 13.0,
    ai_grip: None,
    steer: Steer { max: 0.52, rate: 5.0 },
    grip: [1.12, 0.92, 0.85, 0.9, 0.85, 0.8, 1.05, 0.9],
    inertia_mul: [1.1, 1.0, 1.5],
    stats: Stats { vitesse: 0.95, accel: 0.9, adherence: 0.6, tout_terrain: 0.3 },
    sound_pitch: 1.05,
    livery: Livery { primary: "#d8352f", secondary: "#1f1d24", accent: "#f0dcc4" },
};

pub const BISON: VehicleSpec = VehicleSpec {
    id: "bison",
    name: "Bison 4×4",
    tagline: "Gros tout-terrain, imperturbable",
    drive: Drive::Awd,
    mass: 1900.0,
    box_: BodyBox { min_x: -0.98, max_x: 0.98, min_y: -0.42, max_y: 1.22, min_z: -2.12, max_z: 2.2 },
    chassis: [
        ChassisBox { half: [0.96, 0.4, 2.14], offset: [0.0, -0.02, 0.02] },
        ChassisBox { half: [0.72, 0.38, 1.42], offset: [0.0, 0.8, -0.45] },
    ],
    wheels: wheels4(0.92, 1.33, -1.24, -0.05, 0.46, 0.46),
    rest_length: 0.5,
    stiffness: 15.5,
    damping_compression: 2.4,
    damping_relaxation: 2.0,
    roll_influence: 0.3,
    max_travel: 0.44,
    arb: 0.7,
    engine_force: 12600.0,
    top_speed: 33.0,
    gears: &[0.33, 0.5, 0.67, 0.84, 1.0],
    engine_brake: 0.2,
    downforce: 0.0,
    reverse_speed: 8.0,
    brake_decel: 10.0,
    ai_grip: Some(0.85),
    steer: Steer { max: 0.6, rate: 4.2 },
    grip: [0.95, 1.08, 1.22, 1.08, 1.15, 1.3, 1.05, 1.1],
    inertia_mul: [1.25, 1.0, 1.6],
    stats: Stats { vitesse: 0.5, accel: 0.55, adherence: 0.85, tout_terrain: 1.0 },
    sound_pitch: 0.8,
    livery: Livery { primary: "#f2755b", secondary: "#f2dcc2", accent: "#3dbdb7" },
};

pub const CRIQUET: VehicleSpec = VehicleSpec {
    id: "criquet",
    name: "Criquet",
    tagline: "Buggy léger, saute partout",
    drive: Drive::Rwd,
    mass: 760.0,
    box_: BodyBox { min_x: -0.72, max_x: 0.72, min_y: -0.3, max_y: 1.12, min_z: -1.75, max_z: 1.85 },
    chassis: [
        ChassisBox { half: [0.7, 0.3, 1.78], offset: [0.0, 0.0, 0.05] },
        ChassisBox { half: [0.62, 0.38, 0.75], offset: [0.0, 0.72, -0.25] },
    ],
    wheels: wheels4(0.88, 1.25, -1.15, -0.06, 0.4, 0.44),
    rest_length: 0.44,
    stiffness: 20.0,
    damping_compression: 2.2,
    damping_relaxation: 1.9,
    roll_influence: 0.32,
    max_travel: 0.4,
    arb: 0.8,
    engine_force: 7600.0,
    top_speed: 42.0,
    gears: &[0.32, 0.49, 0.66, 0.83, 1.0],
    engine_brake: 0.15,
    downforce: 0.0,
    reverse_speed: 9.0,
    brake_decel: 12.0,
    ai_grip: None,
    steer: Steer { max: 0.6, rate: 5.5 },
    grip: [0.95, 1.12, 1.0, 1.08, 1.15, 1.0, 1.0, 0.95],
    inertia_mul: [1.2, 1.0, 1.3],
    stats: Stats { vitesse: 0.7, accel: 0.95, adherence: 0.7, tout_terrain: 0.85 },
    sound_pitch: 1.45,
    livery: Livery { primary: "#8ac43f", secondary: "#2b2730", accent: "#ff8a2a" },
};

/// All vehicles, in `VEHICLE_ORDER`.
pub static VEHICLES: [VehicleSpec; 4] = [CABRI, MISTRAL, BISON, CRIQUET];
pub const VEHICLE_ORDER: [&str; 4] = ["cabri", "mistral", "bison", "criquet"];

/// Look a vehicle up by id (`"cabri"`, ...).
pub fn vehicle(id: &str) -> Option<&'static VehicleSpec> {
    VEHICLES.iter().find(|v| v.id == id)
}

/// AI liveries (paint variations).
pub const LIVERIES: [Livery; 6] = [
    Livery { primary: "#f2a23a", secondary: "#1f1d24", accent: "#f0dcc4" },
    Livery { primary: "#6b4fd8", secondary: "#f0dcc4", accent: "#3ad8c0" },
    Livery { primary: "#e8e3d8", secondary: "#c2372f", accent: "#1f1d24" },
    Livery { primary: "#1f6b4f", secondary: "#e9d6a3", accent: "#f2a23a" },
    Livery { primary: "#d84f8c", secondary: "#f0dcc4", accent: "#2b2730" },
    Livery { primary: "#2b2730", secondary: "#ffcf3d", accent: "#e8e3d8" },
];
