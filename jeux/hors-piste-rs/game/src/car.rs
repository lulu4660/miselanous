//! The player's car: physics (hp-sim) drives the body node, the licensed model sits on it with
//! its hubs on the physics hubs, wheels follow the suspension, brake lights and dirt follow
//! the driving (same rules as the JS game).
use crate::carassets::{self, CarLook, CarModels, Livery, SLOTS};
use crate::paint::PaintMaterial;
use bevy::prelude::*;
use hp_sim::physics::{CarId, Physics};
use hp_sim::vehicles::{VehicleSpec, s};

const G: f64 = 9.81;

#[derive(Resource)]
pub struct Sim {
    pub phys: Physics,
    pub player: CarId,
}

/// Body node of the player's car (its Transform is the interpolated physics pose).
#[derive(Component)]
pub struct PlayerBody;

/// How the model's wheels follow the physics (per wheel, FL FR RL RR).
#[derive(Component)]
pub struct WheelRig {
    pub base_y: [f32; 4],
    pub rest: f32,
    pub dirt: f32,
    pub dirt_kind: u8,
}

/// Model placement for a spec: the model's hubs on the physics hubs at static rest, its tyres on
/// the ground although the physics radius differs a little from the model's. Returns the model
/// offset and, per wheel, the wheel node's height at rest (both in the body frame).
pub fn placement(spec: &VehicleSpec, model: &carassets::CarModel) -> (Vec3, [f32; 4], f32) {
    let rest_comp = G / (4.0 * spec.stiffness);
    let rest = spec.rest_length - rest_comp;
    let w0 = &spec.wheels[0];
    let (r_phys, r_vis) = (w0.radius, model.wheels[0].r as f64);
    let oy = (w0.y - rest) - (r_phys - r_vis) - model.wheels[0].y as f64;
    let oz = (spec.wheels[0].z + spec.wheels[2].z) / 2.0;
    let base = std::array::from_fn(|i| {
        let w = &spec.wheels[i];
        let mw = model.wheels[i];
        // physics tyre bottom at rest == model tyre bottom (per wheel: the radii can differ front/rear)
        let fix = (w.y - rest - w.radius) - (oy + mw.y as f64 - mw.r as f64);
        (mw.y as f64 + fix) as f32
    });
    (Vec3::new(0.0, oy as f32, oz as f32), base, rest as f32)
}

pub fn spawn_player_model(
    commands: &mut Commands,
    models: &CarModels,
    spec: &VehicleSpec,
    livery: &Livery,
    paints: &mut Assets<PaintMaterial>,
    materials: &mut Assets<StandardMaterial>,
) -> Entity {
    let model = &models.0[spec.id];
    let (offset, base_y, rest) = placement(spec, model);
    let body = commands.spawn((Transform::default(), Visibility::default(), PlayerBody)).id();
    let look = carassets::spawn_car_model(commands, body, model, livery, offset, paints, materials);
    commands.entity(body).insert((look, WheelRig { base_y, rest, dirt: 0.0, dirt_kind: 0 }));
    body
}

/// Pose, wheels, brake glow and dirt from the physics state.
pub fn sync_player(
    time: Res<Time>,
    sim: Res<Sim>,
    mut q: Query<(&mut Transform, &mut CarLook, &mut WheelRig), With<PlayerBody>>,
    mut nodes: Query<&mut Transform, Without<PlayerBody>>,
    mut paints: ResMut<Assets<PaintMaterial>>,
    mut mats: ResMut<Assets<StandardMaterial>>,
) {
    let dt = time.delta_secs();
    let car = sim.phys.car(sim.player);
    let Ok((mut t, mut look, mut rig)) = q.single_mut() else { return };
    t.translation = car.rpos.as_vec3();
    t.rotation = car.rq.as_quat();
    for i in 0..4 {
        let w = &car.wheels[i];
        if let Ok(mut n) = nodes.get_mut(look.wheel_nodes[i]) {
            n.translation.y = rig.base_y[i] + (rig.rest - w.susp_len as f32);
            n.rotation = Quat::from_euler(EulerRot::YXZ, w.steer_angle as f32, w.spin as f32, 0.0);
        }
    }
    let _ = SLOTS;
    // brake lights: braking forward, or the handbrake
    let braking = ((car.throttle < -0.05 || car.brake > 0.1) && car.forward_speed > 0.5) || car.input.handbrake;
    look.brake_glow += ((if braking { 1.0 } else { 0.0 }) - look.brake_glow) * (dt * 12.0).min(1.0);
    for h in &look.brake {
        if let Some(mut m) = mats.get_mut(h) {
            m.emissive = LinearRgba::rgb(1.0, 0.16, 0.1) * (0.3 + 40.0 * look.brake_glow);
        }
    }
    // dirt: builds up on loose ground, a new kind washes the old one off first (capped at 0.6)
    let surf = car.surface;
    let kind = if surf == s::SNOW || surf == s::SNOWROAD || surf == s::ICE { 3 } else if surf == s::SAND { 2 } else if surf == s::DIRT || surf == s::GRASS { 1 } else { 0 };
    let sp = (car.speed / 20.0).min(1.0) as f32;
    let mut a = rig.dirt;
    if rig.dirt_kind == 0 {
        rig.dirt_kind = 1;
    }
    if kind != 0 && car.grounded_count > 0 {
        if kind != rig.dirt_kind {
            a *= (1.0 - dt * 0.6).max(0.0);
            if a < 0.08 {
                rig.dirt_kind = kind;
            }
        } else {
            a = (a + dt * 0.03 * (0.3 + sp + car.skid as f32)).min(0.6);
        }
    } else {
        a = (a - dt * 0.006).max(0.0);
    }
    if (a - rig.dirt).abs() > 0.002 {
        rig.dirt = a;
        if let Some(mut p) = paints.get_mut(&look.paint) {
            let c = match rig.dirt_kind { 2 => Srgba::hex("c9a173"), 3 => Srgba::hex("eef3fa"), _ => Srgba::hex("7b5a40") }.map(LinearRgba::from).unwrap();
            p.extension.dirt = Vec4::new(c.red, c.green, c.blue, a);
        }
    }
}
