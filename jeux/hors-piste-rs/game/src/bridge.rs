//! The thin JS layer and the game talk through a few exported functions. The page keeps the
//! HTML/CSS interface (steering bar, pedals, garage, menu, credits, minimap) and its touch/keyboard
//! handling; it pushes the driver's input and commands here, and reads back what the HUD shows.
//! wasm is single-threaded: a thread-local holds the shared state, Bevy systems copy it in/out.
use std::cell::RefCell;
use wasm_bindgen::prelude::*;

#[derive(Default, Clone, Copy)]
pub struct DriverInput {
    /// -1 right .. +1 left (car frame), as in the JS game.
    pub steer: f32,
    /// 1 gas, -1 brake / reverse.
    pub throttle: f32,
    pub handbrake: bool,
    pub horn: bool,
}

/// What the page shows: speed, gear, surface, minimap position.
#[derive(Default, Clone, Copy)]
pub struct Hud {
    pub kmh: f32,
    pub gear: i32,
    pub surface: u8,
    pub x: f32,
    pub z: f32,
    pub heading: f32,
    pub fps: f32,
    pub ready: bool,
    /// Frames rendered (the page watches it to detect a stopped engine).
    pub frame: u32,
    /// Render scale (pixels per CSS pixel) chosen by the adaptive resolution.
    pub scale: f32,
}

#[derive(Clone, Debug)]
pub enum Command {
    /// Car id (e.g. "cabri"), livery index, primary and secondary colours ("#rrggbb").
    SwapCar(String, u32, String, String),
    /// "chase" | "high" | "bonnet" | "cinema"
    View(String),
    /// Back on the nearest road point.
    Respawn,
    /// Garage (car shown, no driving) or play.
    Mode(String),
    /// Effects level 0..3 (post-processing).
    Fx(u32),
}

#[derive(Default)]
pub struct Shared {
    pub input: DriverInput,
    pub hud: Hud,
    pub commands: Vec<Command>,
    /// Minimap base picture (RGBA, MINIMAP_SIZE²) and the roads, filled once the world exists.
    pub minimap: Vec<u8>,
    pub roads: Vec<f32>,
    /// Other cars for the minimap: [x, z, r, g, b] per car.
    pub others: Vec<f32>,
}

pub const MINIMAP_SIZE: usize = 512;

thread_local! {
    pub static SHARED: RefCell<Shared> = RefCell::new(Shared::default());
}

pub fn with<R>(f: impl FnOnce(&mut Shared) -> R) -> R {
    SHARED.with(|s| f(&mut s.borrow_mut()))
}

#[wasm_bindgen]
pub fn hp_input(steer: f32, throttle: f32, handbrake: bool, horn: bool) {
    with(|s| s.input = DriverInput { steer, throttle, handbrake, horn });
}

#[wasm_bindgen]
pub fn hp_swap_car(id: String, livery: u32, primary: String, secondary: String) {
    with(|s| s.commands.push(Command::SwapCar(id, livery, primary, secondary)));
}

#[wasm_bindgen]
pub fn hp_view(view: String) {
    with(|s| s.commands.push(Command::View(view)));
}

#[wasm_bindgen]
pub fn hp_respawn() {
    with(|s| s.commands.push(Command::Respawn));
}

#[wasm_bindgen]
pub fn hp_mode(mode: String) {
    with(|s| s.commands.push(Command::Mode(mode)));
}

#[wasm_bindgen]
pub fn hp_fx(level: u32) {
    with(|s| s.commands.push(Command::Fx(level)));
}

/// [kmh, gear, surface, x, z, heading, fps, ready, frame, render scale]
#[wasm_bindgen]
pub fn hp_hud() -> Vec<f32> {
    with(|s| {
        let h = s.hud;
        vec![h.kmh, h.gear as f32, h.surface as f32, h.x, h.z, h.heading, h.fps, if h.ready { 1.0 } else { 0.0 }, h.frame as f32, h.scale]
    })
}

#[wasm_bindgen]
pub fn hp_minimap_size() -> u32 {
    MINIMAP_SIZE as u32
}

/// Minimap base picture, RGBA (empty until the world is built).
#[wasm_bindgen]
pub fn hp_minimap_base() -> Vec<u8> {
    with(|s| s.minimap.clone())
}

/// Roads: [count, then per road: closed (0/1), n, then n × (x, z, type)].
#[wasm_bindgen]
pub fn hp_roads() -> Vec<f32> {
    with(|s| s.roads.clone())
}

/// Other cars: [x, z, r, g, b] per car.
#[wasm_bindgen]
pub fn hp_others() -> Vec<f32> {
    with(|s| s.others.clone())
}

/// Shading and colours as in the JS minimap (surface palette, light from the north-west).
pub fn publish_world(world: &hp_sim::world::World) {
    use hp_sim::world::surf;
    let sz = MINIMAP_SIZE;
    let mut img = vec![0u8; sz * sz * 4];
    for y in 0..sz {
        for x in 0..sz {
            let wx = -world.half + (x as f64 + 0.5) * world.size / sz as f64;
            let wz = -world.half + (y as f64 + 0.5) * world.size / sz as f64;
            let (n, _) = world.normal_at(wx, wz);
            let sh = 0.72 + 0.28 * (-n[0] * 0.6 + n[1] * 0.6 - n[2] * 0.5).max(0.0);
            let c: [f64; 3] = match world.surface_at(wx, wz) {
                s if s == surf::SNOW => [236.0, 241.0, 250.0],
                s if s == surf::GRASS => [128.0, 172.0, 92.0],
                s if s == surf::SAND => [222.0, 168.0, 108.0],
                s if s == surf::ROCK => [150.0, 140.0, 140.0],
                s if s == surf::ICE => [180.0, 222.0, 240.0],
                _ => [190.0, 132.0, 88.0],
            };
            let o = (y * sz + x) * 4;
            for k in 0..3 {
                img[o + k] = (c[k] * sh) as u8;
            }
            img[o + 3] = 255;
        }
    }
    let mut roads = vec![world.roads.len() as f32];
    for r in &world.roads {
        roads.push(if r.closed { 1.0 } else { 0.0 });
        roads.push(r.pts.len() as f32);
        for p in &r.pts {
            roads.extend_from_slice(&[p.x as f32, p.z as f32, p.ty as f32]);
        }
    }
    with(|s| {
        s.minimap = img;
        s.roads = roads;
    });
}
