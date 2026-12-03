//! Hors Piste (Rust/Bevy). Rendering and game loop; the simulation lives in `hp-sim`, the HTML
//! interface in `web/` (see bridge.rs).
mod bridge;
mod carassets;
mod paint;
mod terrain;

use bevy::{
    core_pipeline::tonemapping::Tonemapping, light::CascadeShadowConfigBuilder, post_process::bloom::Bloom, prelude::*,
};
use carassets::{CarLook, CarModels, Livery};
use paint::{PaintMaterial, PaintPlugin};
use terrain::{TerrainExt, TerrainMaterial, TerrainPlugin};
use hp_sim::world::World;

#[derive(Resource)]
struct Map(World);

fn main() {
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
        .add_plugins((PaintPlugin, TerrainPlugin))
        .insert_resource({ let w = World::new(11); bridge::publish_world(&w); Map(w) })
        .insert_resource(ClearColor(Color::srgb(0.94, 0.78, 0.72)))
        .add_systems(Startup, (carassets::load_car_models, setup).chain())
        .insert_resource(GameState { mode: Mode::Garage, view: View::Chase, car: "cabri".into(), livery: Livery { primary: Color::srgb_u8(0x2f, 0x7f, 0xe8), secondary: Some(Color::srgb_u8(0xf0, 0xdc, 0xc4)) } })
        .add_systems(Update, (apply_commands, drive_placeholder, follow_camera, hud_out).chain())
        .run();
}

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
    car: String,
    livery: Livery,
}

fn parse_hex(s: &str) -> Option<Color> {
    Srgba::hex(s.trim_start_matches('#')).ok().map(Color::from)
}

#[derive(Component)]
struct PlayerBody {
    speed: f32,
    heading: f32,
}

#[derive(Component)]
struct ChaseCam;

fn setup(
    mut commands: Commands,
    mut meshes: ResMut<Assets<Mesh>>,
    mut materials: ResMut<Assets<StandardMaterial>>,
    mut paints: ResMut<Assets<PaintMaterial>>,
    mut terrain_mats: ResMut<Assets<TerrainMaterial>>,
    mut images: ResMut<Assets<Image>>,
    models: Res<CarModels>,
    map: Res<Map>,
) {
    let sun_dir = Vec3::new(-0.5, 0.45, 0.74).normalize();
    commands.spawn((
        Camera3d::default(),
        Tonemapping::TonyMcMapface,
        Bloom::NATURAL,
        DistanceFog { color: Color::srgb(0.94, 0.78, 0.72), falloff: FogFalloff::Linear { start: 40.0, end: 420.0 }, ..default() },
        Transform::from_xyz(0.0, 4.0, -9.0).looking_at(Vec3::ZERO, Vec3::Y),
        ChaseCam,
    ));
    commands.spawn((
        DirectionalLight { illuminance: 18000.0, shadow_maps_enabled: true, color: Color::srgb(1.0, 0.85, 0.68), ..default() },
        Transform::from_translation(sun_dir).looking_at(Vec3::ZERO, Vec3::Y),
        CascadeShadowConfigBuilder { first_cascade_far_bound: 30.0, maximum_distance: 80.0, num_cascades: 1, ..default() }.build(),
    ));
    commands.insert_resource(GlobalAmbientLight { color: Color::srgb(0.7, 0.78, 0.94), brightness: 900.0, ..default() });
    let noise = images.add(terrain::noise_texture(256));
    let tmat = terrain_mats.add(TerrainMaterial {
        base: StandardMaterial { base_color: Color::WHITE, perceptual_roughness: 0.95, reflectance: 0.3, ..default() },
        extension: TerrainExt { sun: sun_dir.extend(0.0), noise },
    });
    terrain::spawn_terrain(&mut commands, &map.0, &mut meshes, tmat, 50);
    let sp = &map.0.spawn;
    let t = Transform::from_xyz(sp.x as f32, map.0.height_at(sp.x, sp.z) as f32, sp.z as f32).with_rotation(Quat::from_rotation_y(sp.heading as f32));
    spawn_player(&mut commands, &models, "cabri", &Livery { primary: Color::srgb_u8(0x2f, 0x7f, 0xe8), secondary: Some(Color::srgb_u8(0xf0, 0xdc, 0xc4)) }, t, sp.heading as f32, &mut paints, &mut materials);
}

#[allow(clippy::too_many_arguments)]
fn spawn_player(commands: &mut Commands, models: &CarModels, id: &str, livery: &Livery, t: Transform, heading: f32, paints: &mut Assets<PaintMaterial>, materials: &mut Assets<StandardMaterial>) {
    let body = commands.spawn((t, Visibility::default(), PlayerBody { speed: 0.0, heading })).id();
    let model = &models.0[id];
    // model hubs at the wheel radius above the ground (placeholder until the physics port lands)
    let offset = Vec3::new(0.0, model.wheels[0].r - model.wheels[0].y, 0.0);
    let look = carassets::spawn_car_model(commands, body, model, livery, offset, paints, materials);
    commands.entity(body).insert(look);
}

/// Commands from the page: car / livery, garage or play, camera view, respawn.
#[allow(clippy::too_many_arguments)]
fn apply_commands(
    mut commands: Commands,
    mut state: ResMut<GameState>,
    models: Res<CarModels>,
    map: Res<Map>,
    mut paints: ResMut<Assets<PaintMaterial>>,
    mut materials: ResMut<Assets<StandardMaterial>>,
    player: Query<(Entity, &Transform, &PlayerBody)>,
) {
    let cmds = bridge::with(|s| std::mem::take(&mut s.commands));
    for c in cmds {
        match c {
            bridge::Command::SwapCar(id, _k, primary, secondary) => {
                if !models.0.contains_key(&id) {
                    continue;
                }
                state.car = id.clone();
                state.livery = Livery { primary: parse_hex(&primary).unwrap_or(Color::WHITE), secondary: parse_hex(&secondary) };
                let Ok((e, t, b)) = player.single() else { continue };
                let (t, heading) = (*t, b.heading);
                commands.entity(e).despawn();
                spawn_player(&mut commands, &models, &id, &state.livery, t, heading, &mut paints, &mut materials);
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
                if let Ok((e, _, _)) = player.single() {
                    let sp = &map.0.spawn;
                    commands.entity(e).insert((Transform::from_xyz(sp.x as f32, map.0.height_at(sp.x, sp.z) as f32, sp.z as f32), PlayerBody { speed: 0.0, heading: sp.heading as f32 }));
                }
            }
            bridge::Command::Fx(_) => {}
        }
    }
}

/// Temporary kinematic car so the page, input and camera can be checked before the physics port.
fn drive_placeholder(time: Res<Time>, map: Res<Map>, state: Res<GameState>, mut q: Query<(&mut Transform, &mut PlayerBody, &CarLook)>, mut wheels: Query<&mut Transform, Without<PlayerBody>>) {
    let dt = time.delta_secs().min(0.05);
    let input = if state.mode == Mode::Play { bridge::with(|s| s.input) } else { bridge::DriverInput::default() };
    for (mut t, mut b, look) in &mut q {
        b.speed += (input.throttle * 12.0 - b.speed * 0.25) * dt;
        b.heading += input.steer * b.speed.clamp(-8.0, 8.0) * 0.08 * dt;
        let fwd = Vec3::new(b.heading.sin(), 0.0, b.heading.cos());
        t.translation += fwd * b.speed * dt;
        t.translation.y = map.0.height_at(t.translation.x as f64, t.translation.z as f64) as f32;
        t.rotation = Quat::from_rotation_y(b.heading);
        for (i, w) in look.wheel_nodes.iter().enumerate() {
            if let Ok(mut wt) = wheels.get_mut(*w) {
                let r = look.wheels[i].r;
                let steer = if i < 2 { input.steer * 0.45 } else { 0.0 };
                let spin = wt.rotation.to_euler(EulerRot::YXZ).1 + b.speed * dt / r;
                wt.rotation = Quat::from_euler(EulerRot::YXZ, steer, spin, 0.0);
            }
        }
    }
}

/// Camera views as in the JS game: chase, high (plunging), bonnet; the garage frames the car
/// from behind and slowly drifts around it.
fn follow_camera(time: Res<Time>, state: Res<GameState>, car: Query<&Transform, With<PlayerBody>>, mut cam: Query<(&mut Transform, &mut Projection), (With<ChaseCam>, Without<PlayerBody>)>) {
    let (Ok(c), Ok((mut t, mut proj))) = (car.single(), cam.single_mut()) else { return };
    let fwd = c.rotation * Vec3::Z;
    let flat = Vec3::new(fwd.x, 0.0, fwd.z).normalize_or(Vec3::Z);
    let (want, look, fov, stiff) = match (state.mode, state.view) {
        (Mode::Garage, _) => {
            let a = (time.elapsed_secs() * 0.12).sin() * 0.35;
            let back = Quat::from_rotation_y(a) * -flat;
            (c.translation + back * 6.2 + Vec3::Y * 2.0, c.translation + Vec3::Y * 0.7 - flat * 0.5, 46.0f32, 3.0)
        }
        (_, View::Chase) => (c.translation - flat * 7.5 + Vec3::Y * 3.2, c.translation + Vec3::Y * 0.9 + flat * 3.0, 58.0, 6.0),
        (_, View::High) => (c.translation - flat * 20.0 + Vec3::Y * 30.0, c.translation + flat * 7.0, 52.0, 4.0),
        (_, View::Bonnet) => {
            let p = c.translation + c.rotation * Vec3::new(0.0, 1.05, 2.3);
            (p, p + fwd * 10.0 - Vec3::Y * 0.6, 70.0, 40.0)
        }
    };
    let k = 1.0 - (-time.delta_secs() * stiff).exp();
    t.translation = if state.view == View::Bonnet && state.mode == Mode::Play { want } else { t.translation.lerp(want, k) };
    t.look_at(look, Vec3::Y);
    if let Projection::Perspective(p) = proj.as_mut() {
        p.fov += (fov.to_radians() - p.fov) * k;
    }
}

fn hud_out(time: Res<Time>, car: Query<(&Transform, &PlayerBody)>) {
    let Ok((t, b)) = car.single() else { return };
    let fps = 1.0 / time.delta_secs().max(1e-4);
    bridge::with(|s| {
        s.hud.kmh = b.speed.abs() * 3.6;
        s.hud.x = t.translation.x;
        s.hud.z = t.translation.z;
        s.hud.heading = b.heading;
        s.hud.fps = s.hud.fps * 0.95 + fps * 0.05;
        s.hud.ready = true;
    });
}
