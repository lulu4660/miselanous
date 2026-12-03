//! Gate scene: how big and how fast is a Bevy build in the browser?
use bevy::{
    core_pipeline::tonemapping::Tonemapping, light::CascadeShadowConfigBuilder, post_process::bloom::Bloom, prelude::*,
    window::WindowResolution,
};

fn main() {
    App::new()
        .add_plugins(DefaultPlugins.set(WindowPlugin {
            primary_window: Some(Window {
                canvas: Some("#game".into()),
                fit_canvas_to_parent: true,
                prevent_default_event_handling: false,
                resolution: WindowResolution::default(),
                ..default()
            }),
            ..default()
        }))
        .insert_resource(ClearColor(Color::srgb(0.94, 0.78, 0.72)))
        .add_systems(Startup, setup)
        .add_systems(Update, spin)
        .run();
}

#[derive(Component)]
struct Spin;

fn setup(mut commands: Commands, mut meshes: ResMut<Assets<Mesh>>, mut materials: ResMut<Assets<StandardMaterial>>) {
    commands.spawn((
        Camera3d::default(),
        Tonemapping::TonyMcMapface,
        Bloom::NATURAL,
        DistanceFog { color: Color::srgb(0.94, 0.78, 0.72), falloff: FogFalloff::Linear { start: 30.0, end: 300.0 }, ..default() },
        Transform::from_xyz(0.0, 12.0, 30.0).looking_at(Vec3::new(0.0, 2.0, 0.0), Vec3::Y),
    ));
    commands.spawn((
        DirectionalLight { illuminance: 20000.0, shadow_maps_enabled: true, color: Color::srgb(1.0, 0.85, 0.68), ..default() },
        Transform::from_xyz(-5.0, 4.5, 7.4).looking_at(Vec3::ZERO, Vec3::Y),
        CascadeShadowConfigBuilder { first_cascade_far_bound: 25.0, maximum_distance: 120.0, num_cascades: 2, ..default() }.build(),
    ));
    commands.spawn((
        Mesh3d(meshes.add(Plane3d::default().mesh().size(1000.0, 1000.0))),
        MeshMaterial3d(materials.add(StandardMaterial { base_color: Color::srgb(0.35, 0.55, 0.25), perceptual_roughness: 1.0, ..default() })),
    ));
    let cone = meshes.add(Cone { radius: 1.6, height: 5.0 });
    let green = materials.add(StandardMaterial { base_color: Color::srgb(0.2, 0.4, 0.25), perceptual_roughness: 0.9, ..default() });
    let mut s: u32 = 12345;
    let mut rnd = || { s ^= s << 13; s ^= s >> 17; s ^= s << 5; (s as f32) / (u32::MAX as f32) };
    for _ in 0..3000 {
        let (x, z) = (rnd() * 400.0 - 200.0, rnd() * 400.0 - 200.0);
        commands.spawn((Mesh3d(cone.clone()), MeshMaterial3d(green.clone()), Transform::from_xyz(x, 2.5, z)));
    }
    commands.spawn((
        Mesh3d(meshes.add(Cuboid::new(1.8, 1.2, 4.0))),
        MeshMaterial3d(materials.add(StandardMaterial { base_color: Color::srgb(0.2, 0.45, 0.95), emissive: LinearRgba::rgb(0.0, 0.0, 0.0), perceptual_roughness: 0.3, ..default() })),
        Transform::from_xyz(0.0, 0.6, 0.0),
        Spin,
    ));
}

fn spin(time: Res<Time>, mut q: Query<&mut Transform, With<Spin>>) {
    for mut t in &mut q { t.rotate_y(time.delta_secs()); }
}
