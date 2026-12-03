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
        .insert_resource(Map(World::new(11)))
        .insert_resource(ClearColor(Color::srgb(0.94, 0.78, 0.72)))
        .add_systems(Startup, (carassets::load_car_models, setup).chain())
        .add_systems(Update, (drive_placeholder, follow_camera, hud_out).chain())
        .run();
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
    let body = commands.spawn((Transform::from_xyz(sp.x as f32, map.0.height_at(sp.x, sp.z) as f32, sp.z as f32), Visibility::default(), PlayerBody { speed: 0.0, heading: sp.heading as f32 })).id();
    let model = &models.0["cabri"];
    // model hubs at the wheel radius above the ground (placeholder until the physics port lands)
    let offset = Vec3::new(0.0, model.wheels[0].r - model.wheels[0].y, 0.0);
    let look = carassets::spawn_car_model(
        &mut commands,
        body,
        model,
        &Livery { primary: Color::srgb_u8(0x2f, 0x7f, 0xe8), secondary: Some(Color::srgb_u8(0xf0, 0xdc, 0xc4)) },
        offset,
        &mut paints,
        &mut materials,
    );
    commands.entity(body).insert(look);
}

/// Temporary kinematic car so the page, input and camera can be checked before the physics port.
fn drive_placeholder(time: Res<Time>, map: Res<Map>, mut q: Query<(&mut Transform, &mut PlayerBody, &CarLook)>, mut wheels: Query<&mut Transform, Without<PlayerBody>>) {
    let dt = time.delta_secs().min(0.05);
    let input = bridge::with(|s| s.input);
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

fn follow_camera(time: Res<Time>, car: Query<&Transform, With<PlayerBody>>, mut cam: Query<&mut Transform, (With<ChaseCam>, Without<PlayerBody>)>) {
    let (Ok(c), Ok(mut t)) = (car.single(), cam.single_mut()) else { return };
    let back = c.rotation * Vec3::new(0.0, 0.0, -1.0);
    let want = c.translation + back * 7.5 + Vec3::Y * 3.2;
    let k = 1.0 - (-time.delta_secs() * 6.0).exp();
    t.translation = t.translation.lerp(want, k);
    t.look_at(c.translation + Vec3::Y * 0.9 + c.rotation * Vec3::Z * 3.0, Vec3::Y);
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
