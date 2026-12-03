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
}

#[derive(Clone, Debug)]
pub enum Command {
    /// Car id (e.g. "cabri") and livery index.
    SwapCar(String, u32),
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
}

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
pub fn hp_swap_car(id: String, livery: u32) {
    with(|s| s.commands.push(Command::SwapCar(id, livery)));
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

/// [kmh, gear, surface, x, z, heading, fps, ready]
#[wasm_bindgen]
pub fn hp_hud() -> Vec<f32> {
    with(|s| {
        let h = s.hud;
        vec![h.kmh, h.gear as f32, h.surface as f32, h.x, h.z, h.heading, h.fps, if h.ready { 1.0 } else { 0.0 }]
    })
}
