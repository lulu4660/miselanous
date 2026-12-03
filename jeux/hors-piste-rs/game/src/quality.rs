//! Smoothness: (1) adaptive render resolution, as in the JS game: start below the screen's
//! full pixel density and move with the measured frame time; (2) warm-up: every material is drawn
//! once (tiny, in front of the camera, shadows included) behind the loading screen, so the
//! browser compiles all the shaders before driving instead of freezing the first time a fir,
//! a cactus or another car comes into view.
use bevy::{prelude::*, window::PrimaryWindow};

#[derive(Resource)]
pub struct RenderScale {
    pub scale: f32,
    max: f32,
    acc: f32,
    frames: u32,
    cooldown: f32,
    started: bool,
}
impl Default for RenderScale {
    fn default() -> Self {
        Self { scale: 1.0, max: 2.4, acc: 0.0, frames: 0, cooldown: 3.0, started: false }
    }
}

pub fn adapt_resolution(time: Res<Time>, mut rs: ResMut<RenderScale>, mut win: Query<&mut Window, With<PrimaryWindow>>, warm: Res<Warmup>) {
    let Ok(mut w) = win.single_mut() else { return };
    if !rs.started {
        let base = w.resolution.base_scale_factor().max(1.0);
        rs.max = base.min(2.4);
        rs.scale = base.min(1.5);
        w.resolution.set_scale_factor_override(Some(rs.scale));
        rs.started = true;
        return;
    }
    if !warm.done {
        return;
    }
    let dt = time.delta_secs();
    rs.acc += dt;
    rs.frames += 1;
    rs.cooldown -= dt;
    if rs.acc < 2.0 {
        return;
    }
    let avg = rs.acc / rs.frames as f32;
    rs.acc = 0.0;
    rs.frames = 0;
    if rs.cooldown > 0.0 {
        return;
    }
    let old = rs.scale;
    if avg > 0.0195 && rs.scale > 1.0 {
        rs.scale = (rs.scale - if avg > 0.03 { 0.3 } else { 0.15 }).max(1.0);
        rs.cooldown = 4.0;
    } else if avg < 0.0135 && rs.scale < rs.max - 0.01 {
        rs.scale = (rs.scale + 0.1).min(rs.max);
        rs.cooldown = 3.0;
    }
    if rs.scale != old {
        w.resolution.set_scale_factor_override(Some(rs.scale));
    }
}

/// Entities drawn during the warm-up (removed afterwards).
#[derive(Resource, Default)]
pub struct Warmup {
    pub entities: Vec<Entity>,
    pub frames: u32,
    pub done: bool,
}

/// Number of frames the warm-up objects stay (pipelines are compiled on the first ones).
const WARM_FRAMES: u32 = 12;

pub fn run_warmup(mut commands: Commands, mut warm: ResMut<Warmup>) {
    if warm.done {
        return;
    }
    warm.frames += 1;
    if warm.frames >= WARM_FRAMES {
        for e in warm.entities.drain(..) {
            commands.entity(e).despawn();
        }
        warm.done = true;
    }
}
