//! Hors Piste (Rust/Bevy). Rendering and game loop; the simulation lives in `hp-sim`, the HTML
//! interface in `web/` (see bridge.rs).
mod bridge;
mod car;
mod carassets;
mod paint;
mod quality;
mod scenery;
mod sky;
mod terrain;

use bevy::{
    core_pipeline::tonemapping::Tonemapping, light::CascadeShadowConfigBuilder, post_process::bloom::Bloom, prelude::*,
};
use car::{PlayerBody, Sim};
use carassets::{CarModels, Livery};
use hp_sim::{
    physics::{Physics, TerrainGrid},
    vehicles::vehicle,
    world::World,
};
use paint::{PaintMaterial, PaintPlugin};
use std::sync::Arc;
use terrain::{TerrainExt, TerrainMaterial, TerrainPlugin};

#[derive(Resource)]
struct Map(Arc<World>);

#[derive(Resource)]
struct Placed(hp_sim::scenery::Scenery);

#[derive(PartialEq, Clone, Copy)]
enum Mode {
    Garage,
    Play,
}
#[derive(PartialEq, Clone, Copy)]
enum View {
    Chase,
    High,
    Bonnet,
}
#[derive(Resource)]
struct GameState {
    mode: Mode,
    view: View,
}

#[derive(Component)]
struct GameCam;

fn main() {
    let world = Arc::new(World::new(11));
    bridge::publish_world(&world);
    let grid = TerrainGrid::new(world.n, world.cell, world.half, world.heights.clone());
    let mut phys = Physics::new(grid, world.clone());
    // scenery (exact port of the JS placement); its trunks, rocks and outcrops are obstacles
    let placed = hp_sim::scenery::place_scenery(&world, &hp_sim::scenery::Quality::MEDIUM, &hp_sim::scenery::VariantTable::BUILTIN);
    for o in &placed.obstacles {
        phys.add_obstacle(*o);
    }
    let player = phys.add_vehicle(vehicle("cabri").expect("cabri"), true);
    phys.car_mut(player).assist = 1.0;
    let sp = &world.spawn;
    phys.reset_car(player, sp.x, sp.z, sp.heading);
    App::new()
        .add_plugins(DefaultPlugins.set(WindowPlugin {
            primary_window: Some(Window {
                canvas: Some("#game".into()),
                fit_canvas_to_parent: true,
                prevent_default_event_handling: false,
                ..default()
            }),
            ..default()
        }))
        .add_plugins((PaintPlugin, TerrainPlugin, sky::SkyPlugin, scenery::SceneryPlugin))
        .insert_resource(Map(world))
        .insert_resource(Sim { phys, player })
        .insert_resource(Placed(placed))
        .insert_resource(GameState { mode: Mode::Garage, view: View::Chase })
        .init_resource::<quality::Warmup>()
        .init_resource::<quality::RenderScale>()
        .insert_resource(ClearColor(Color::srgb(0.94, 0.78, 0.72)))
        .add_systems(Startup, (carassets::load_car_models, setup).chain())
        .add_systems(Update, (apply_commands, step_physics, car::sync_player, follow_camera, hud_out, quality::run_warmup, quality::adapt_resolution).chain())
        .run();
}

fn setup(
    mut commands: Commands,
    mut meshes: ResMut<Assets<Mesh>>,
    mut materials: ResMut<Assets<StandardMaterial>>,
    mut paints: ResMut<Assets<PaintMaterial>>,
    mut terrain_mats: ResMut<Assets<TerrainMaterial>>,
    mut images: ResMut<Assets<Image>>,
    mut skies: ResMut<Assets<sky::SkyMaterial>>,
    mut mtns: ResMut<Assets<sky::MountainMaterial>>,
    mut foliage: ResMut<Assets<scenery::FoliageMaterial>>,
    placed: Res<Placed>,
    models: Res<CarModels>,
    map: Res<Map>,
    sim: Res<Sim>,
) {
    let sun_dir = Vec3::new(-0.5, 0.45, 0.74).normalize();
    let cam = commands.spawn((
        Camera3d::default(),
        Tonemapping::TonyMcMapface,
        Bloom::NATURAL,
        DistanceFog { color: Color::srgb(0.94, 0.78, 0.72), falloff: FogFalloff::Linear { start: 40.0, end: 420.0 }, ..default() },
        Transform::from_xyz(0.0, 4.0, -9.0).looking_at(Vec3::ZERO, Vec3::Y),
        Projection::Perspective(PerspectiveProjection { far: 4000.0, ..default() }),
        GameCam,
    )).id();
    commands.spawn((
        DirectionalLight { illuminance: 18000.0, shadow_maps_enabled: true, color: Color::srgb(1.0, 0.85, 0.68), ..default() },
        Transform::from_translation(sun_dir).looking_at(Vec3::ZERO, Vec3::Y),
        CascadeShadowConfigBuilder { first_cascade_far_bound: 30.0, maximum_distance: 80.0, num_cascades: 1, ..default() }.build(),
    ));
    commands.insert_resource(GlobalAmbientLight { color: Color::srgb(0.7, 0.78, 0.94), brightness: 900.0, ..default() });
    let noise = images.add(terrain::noise_texture(256));
    let tmat = terrain_mats.add(TerrainMaterial {
        base: StandardMaterial { base_color: Color::WHITE, perceptual_roughness: 0.95, reflectance: 0.3, ..default() },
        extension: TerrainExt { sun: sun_dir.extend(0.0), noise: noise.clone() },
    });
    terrain::spawn_terrain(&mut commands, &map.0, &mut meshes, tmat, 50);
    sky::spawn_sky(&mut commands, &map.0, &mut meshes, &mut skies, &mut mtns, noise.clone(), sun_dir);
    let foliage_mats = scenery::spawn_scenery(&mut commands, &placed.0, 340.0, &mut meshes, &mut foliage);
    // warm-up: every material once, tiny, in front of the camera (shaders compiled behind the
    // loading screen); all four cars too
    let warm_root = commands.spawn((Transform::from_xyz(0.0, 0.0, -4.0).with_scale(Vec3::splat(0.01)), Visibility::default())).id();
    commands.entity(cam).add_child(warm_root);
    let tri = meshes.add(scenery::warm_mesh());
    let mut warm = vec![warm_root];
    for m in foliage_mats {
        let e = commands.spawn((Mesh3d(tri.clone()), MeshMaterial3d(m))).id();
        commands.entity(warm_root).add_child(e);
    }
    for id in hp_sim::vehicles::VEHICLE_ORDER {
        let spec = vehicle(id).expect("vehicle");
        let lv = Livery { primary: parse_hex(spec.livery.primary).unwrap(), secondary: parse_hex(spec.livery.secondary) };
        let body = commands.spawn((Transform::default(), Visibility::default())).id();
        carassets::spawn_car_model(&mut commands, body, &models.0[spec.id], &lv, Vec3::ZERO, &mut paints, &mut materials);
        commands.entity(warm_root).add_child(body);
    }
    warm.shrink_to_fit();
    commands.insert_resource(quality::Warmup { entities: warm, frames: 0, done: false });
    let spec = &sim.phys.car(sim.player).spec;
    car::spawn_player_model(&mut commands, &models, spec, &Livery { primary: parse_hex(spec.livery.primary).unwrap(), secondary: parse_hex(spec.livery.secondary) }, &mut paints, &mut materials);
}

fn parse_hex(s: &str) -> Option<Color> {
    Srgba::hex(s.trim_start_matches('#')).ok().map(Color::from)
}

/// Commands from the page: car / livery, garage or play, camera view, respawn.
#[allow(clippy::too_many_arguments)]
fn apply_commands(
    mut commands: Commands,
    mut state: ResMut<GameState>,
    mut sim: ResMut<Sim>,
    models: Res<CarModels>,
    map: Res<Map>,
    mut paints: ResMut<Assets<PaintMaterial>>,
    mut materials: ResMut<Assets<StandardMaterial>>,
    player: Query<Entity, With<PlayerBody>>,
) {
    let cmds = bridge::with(|s| std::mem::take(&mut s.commands));
    for c in cmds {
        match c {
            bridge::Command::SwapCar(id, _k, primary, secondary) => {
                let (Some(spec), true) = (vehicle(&id), models.0.contains_key(id.as_str())) else { continue };
                let livery = Livery { primary: parse_hex(&primary).unwrap_or(Color::WHITE), secondary: parse_hex(&secondary) };
                // same car: only the paint changes; else a new car in the old one's place
                let old = sim.player;
                if sim.phys.car(old).spec.id != spec.id {
                    let (x, z, heading) = { let c = sim.phys.car(old); (c.pos.x, c.pos.z, c.heading_yaw()) };
                    sim.phys.set_active(old, false);
                    let id = sim.phys.add_vehicle(spec, true);
                    sim.phys.car_mut(id).assist = 1.0;
                    sim.phys.reset_car(id, x, z, heading);
                    sim.player = id;
                }
                for e in &player {
                    commands.entity(e).despawn();
                }
                car::spawn_player_model(&mut commands, &models, spec, &livery, &mut paints, &mut materials);
            }
            bridge::Command::Mode(m) => state.mode = if m == "play" { Mode::Play } else { Mode::Garage },
            bridge::Command::View(v) => {
                state.view = match v.as_str() {
                    "high" => View::High,
                    "bonnet" => View::Bonnet,
                    _ => View::Chase,
                }
            }
            bridge::Command::Respawn => {
                // nearest road point, facing along the road
                let p = sim.phys.car(sim.player).pos;
                let mut best = (f64::MAX, 0.0, 0.0, 0.0);
                for r in &map.0.roads {
                    for q in &r.pts {
                        let d = (q.x - p.x).powi(2) + (q.z - p.z).powi(2);
                        if d < best.0 {
                            best = (d, q.x + q.tz * 2.2, q.z - q.tx * 2.2, q.tx.atan2(q.tz));
                        }
                    }
                }
                let id = sim.player;
                sim.phys.reset_car(id, best.1, best.2, best.3);
            }
            bridge::Command::Fx(_) => {}
        }
    }
}

/// Driver input in, fixed 60 Hz steps (the garage holds the car on the brake, like the JS game).
fn step_physics(time: Res<Time>, state: Res<GameState>, mut sim: ResMut<Sim>) {
    let id = sim.player;
    let inp = bridge::with(|s| s.input);
    let car = sim.phys.car_mut(id);
    if state.mode == Mode::Play {
        car.input.throttle = inp.throttle as f64;
        car.input.steer = inp.steer as f64;
        car.input.brake = 0.0;
        car.input.handbrake = inp.handbrake;
    } else {
        car.input.throttle = 0.0;
        car.input.steer = 0.0;
        car.input.brake = 0.6;
        car.input.handbrake = false;
    }
    sim.phys.update(time.delta_secs_f64());
    sim.phys.drain_events();
}

/// Camera views as in the JS game: chase, high (plunging), bonnet; the garage frames the car
/// from behind and slowly drifts around it.
fn follow_camera(time: Res<Time>, state: Res<GameState>, car: Query<&Transform, With<PlayerBody>>, mut cam: Query<(&mut Transform, &mut Projection), (With<GameCam>, Without<PlayerBody>)>) {
    let (Ok(c), Ok((mut t, mut proj))) = (car.single(), cam.single_mut()) else { return };
    let fwd = c.rotation * Vec3::Z;
    let flat = Vec3::new(fwd.x, 0.0, fwd.z).normalize_or(Vec3::Z);
    let (want, look, fov, stiff) = match (state.mode, state.view) {
        (Mode::Garage, _) => {
            // from behind and a little to the right, the car left of centre (the card sits on the right)
            let a = -0.35 + (time.elapsed_secs() * 0.12).sin() * 0.2;
            let back = Quat::from_rotation_y(a) * -flat;
            let side = Vec3::new(flat.z, 0.0, -flat.x);
            (c.translation + back * 8.5 + Vec3::Y * 2.6, c.translation + Vec3::Y * 0.6 - side * 2.4 + flat * 1.5, 50.0f32, 3.0)
        }
        (_, View::Chase) => (c.translation - flat * 7.5 + Vec3::Y * 3.2, c.translation + Vec3::Y * 0.9 + flat * 3.0, 58.0, 6.0),
        (_, View::High) => (c.translation - flat * 20.0 + Vec3::Y * 30.0, c.translation + flat * 7.0, 52.0, 4.0),
        (_, View::Bonnet) => {
            let p = c.translation + c.rotation * Vec3::new(0.0, 1.05, 2.3);
            (p, p + fwd * 10.0 - c.rotation * Vec3::Y * 0.6, 70.0, 40.0)
        }
    };
    let k = 1.0 - (-time.delta_secs() * stiff).exp();
    t.translation = if state.view == View::Bonnet && state.mode == Mode::Play { want } else { t.translation.lerp(want, k) };
    t.look_at(look, Vec3::Y);
    if let Projection::Perspective(p) = proj.as_mut() {
        p.fov += (fov.to_radians() - p.fov) * k;
    }
}

fn hud_out(time: Res<Time>, sim: Res<Sim>, warm: Res<quality::Warmup>, rs: Res<quality::RenderScale>) {
    let car = sim.phys.car(sim.player);
    let fps = 1.0 / time.delta_secs().max(1e-4);
    bridge::with(|s| {
        s.hud.kmh = (car.forward_speed.abs() * 3.6) as f32;
        s.hud.gear = if car.forward_speed < -0.5 && car.throttle < 0.0 { -1 } else { car.gear as i32 };
        s.hud.surface = car.surface;
        s.hud.x = car.pos.x as f32;
        s.hud.z = car.pos.z as f32;
        s.hud.heading = car.heading_yaw() as f32;
        s.hud.fps = s.hud.fps * 0.95 + fps * 0.05;
        s.hud.ready = warm.done;
        s.hud.scale = rs.scale;
        s.hud.frame = s.hud.frame.wrapping_add(1);
    });
}
