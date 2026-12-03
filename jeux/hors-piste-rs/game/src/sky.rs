//! Sky dome and the ring of distant mountains (port of the JS game's sky.js). The mountains'
//! style follows the region behind them: alpine peaks with snow caps behind the snowfields, blue
//! rolling hills behind the tarmac country, red mesas behind the canyons.
use bevy::{
    asset::{RenderAssetUsages, embedded_asset},
    mesh::{Indices, PrimitiveTopology},
    prelude::*,
    render::render_resource::AsBindGroup,
    shader::ShaderRef,
};
use hp_sim::{noise::create_noise_2d, world::World};

#[derive(Asset, AsBindGroup, Reflect, Debug, Clone)]
pub struct SkyMaterial {
    /// xyz toward the sun, w time
    #[uniform(0)]
    pub sun: Vec4,
    #[uniform(0)]
    pub zenith: Vec4,
    /// w: brightness
    #[uniform(0)]
    pub horizon: Vec4,
    #[uniform(0)]
    pub glow: Vec4,
    #[uniform(0)]
    pub sun_col: Vec4,
    #[uniform(0)]
    pub haze: Vec4,
    #[uniform(0)]
    pub cloud_lit: Vec4,
    #[uniform(0)]
    pub cloud_shade: Vec4,
    #[texture(1)]
    #[sampler(2)]
    pub noise: Handle<Image>,
}
impl Material for SkyMaterial {
    fn fragment_shader() -> ShaderRef {
        "embedded://hors_piste/shaders/sky.wesl".into()
    }
    fn enable_shadows() -> bool {
        false
    }
    fn enable_prepass() -> bool {
        false
    }
}

#[derive(Asset, AsBindGroup, Reflect, Debug, Clone)]
pub struct MountainMaterial {
    /// rgb haze, w brightness
    #[uniform(0)]
    pub haze: Vec4,
    #[uniform(0)]
    pub amt: Vec4,
}
impl Material for MountainMaterial {
    fn fragment_shader() -> ShaderRef {
        "embedded://hors_piste/shaders/mountains.wesl".into()
    }
    fn enable_shadows() -> bool {
        false
    }
    fn enable_prepass() -> bool {
        false
    }
}

/// The dome follows the camera (the sky is infinitely far).
#[derive(Component)]
pub struct SkyDome;

pub struct SkyPlugin;
impl Plugin for SkyPlugin {
    fn build(&self, app: &mut App) {
        embedded_asset!(app, "shaders/sky.wesl");
        embedded_asset!(app, "shaders/mountains.wesl");
        app.add_plugins((MaterialPlugin::<SkyMaterial>::default(), MaterialPlugin::<MountainMaterial>::default()));
        app.add_systems(Update, (follow_camera, tick));
    }
}

fn lin(hex: &str) -> Vec4 {
    let c = LinearRgba::from(Srgba::hex(hex).unwrap());
    Vec4::new(c.red, c.green, c.blue, 1.0)
}

pub fn spawn_sky(commands: &mut Commands, world: &World, meshes: &mut Assets<Mesh>, skies: &mut Assets<SkyMaterial>, mtns: &mut Assets<MountainMaterial>, noise: Handle<Image>, sun: Vec3) {
    // dome: a sphere seen from inside (winding flipped)
    let mut dome = Sphere::new(1500.0).mesh().uv(40, 20);
    if let Some(Indices::U32(idx)) = dome.indices_mut() {
        for t in idx.chunks_exact_mut(3) {
            t.swap(1, 2);
        }
    } else if let Some(Indices::U16(idx)) = dome.indices_mut() {
        for t in idx.chunks_exact_mut(3) {
            t.swap(1, 2);
        }
    }
    let mat = skies.add(SkyMaterial {
        sun: sun.extend(0.0),
        zenith: lin("4a74c8"),
        horizon: lin("f0d6b8"),
        glow: lin("ffbf80"),
        sun_col: lin("fff4da"),
        haze: lin("d8c8bc"),
        cloud_lit: lin("fff2e0"),
        cloud_shade: lin("9aa3c6"),
        noise,
    });
    commands.spawn((Mesh3d(meshes.add(dome)), MeshMaterial3d(mat), SkyDome, bevy::light::NotShadowCaster));

    // ---- distant mountains
    let n = create_noise_2d(4242);
    let nz = |x: f64, y: f64| n.noise(x, y);
    const SEG: usize = 220;
    const RINGS: usize = 7;
    let (mut pos, mut col, mut rise) = (Vec::new(), Vec::new(), Vec::new());
    let snow = Vec3::new(0.957, 0.969, 0.988);
    let rockb = Vec3::new(0.490, 0.525, 0.651);
    let (hill, hill2) = (Vec3::new(0.435, 0.561, 0.659), Vec3::new(0.561, 0.667, 0.690));
    let mesa = [Vec3::new(0.753, 0.439, 0.290), Vec3::new(0.851, 0.584, 0.4), Vec3::new(0.659, 0.353, 0.251), Vec3::new(0.886, 0.690, 0.541)];
    let srgb = |c: Vec3| Vec3::new(c.x.powf(2.2), c.y.powf(2.2), c.z.powf(2.2));
    for i in 0..=SEG {
        let a = (i as f64 / SEG as f64) * std::f64::consts::TAU;
        let (sx, sz) = (a.sin(), a.cos());
        let bw = world.biome_weights(sx * 470.0, sz * 470.0);
        let (ws, wa, wd) = (bw[0], bw[1], bw[2]);
        for r in 0..=RINGS {
            let t = r as f64 / RINGS as f64;
            let radius = 515.0 + t * 430.0 + nz(a * 3.0, 7.0) * 40.0 * t;
            let alp = (nz(a * 9.0, 1.0) * 0.5 + 0.5).max(0.0).powf(1.6) * 210.0 + nz(a * 23.0, 2.0).abs() * 70.0 + 50.0;
            let hil = (nz(a * 5.0, 3.0) * 0.5 + 0.5) * 90.0 + nz(a * 14.0, 4.0).abs() * 30.0 + 30.0;
            let mes = (if nz(a * 6.0, 5.0) > 0.05 { 95.0 } else { 48.0 }) + nz(a * 30.0, 6.0) * 8.0;
            let ridge = alp * ws + hil * wa + mes * wd;
            let prof = if wd > 0.5 { (t * 1.25).powf(0.35).min(1.0) } else { (t * std::f64::consts::FRAC_PI_2).sin() };
            let rim = world.height_at(sx * 495.0, sz * 495.0);
            let h = rim * (1.0 - t) - 6.0 * t + ridge * prof * (0.85 + 0.15 * nz(a * 40.0, r as f64));
            pos.push([(sx * radius) as f32, h as f32, (sz * radius) as f32]);
            rise.push([(h - rim).max(0.0) as f32, 0.0]);
            let snow_line = 150.0 + nz(a * 30.0, 9.0) * 25.0;
            let alp_c = if h > snow_line { snow } else { rockb.lerp(snow, (((h - snow_line + 60.0) / 120.0).max(0.0) * 0.4) as f32) };
            let hil_c = hill.lerp(hill2, (nz(a * 11.0, r as f64) * 0.5 + 0.5) as f32);
            let mes_c = mesa[((h * 0.06 + nz(a * 4.0, 2.0) * 2.0).abs().floor() as usize) % 4];
            let face = ((-(sx as f32 * sun.x + sz as f32 * sun.z)).max(0.0) * 0.35 + 0.75) as f32;
            let c = srgb(alp_c * ws as f32 + hil_c * wa as f32 + mes_c * wd as f32) * face;
            col.push([c.x, c.y, c.z, 1.0]);
        }
    }
    let v = RINGS + 1;
    let mut idx: Vec<u32> = Vec::new();
    for i in 0..SEG {
        for r in 0..RINGS {
            let a0 = (i * v + r) as u32;
            let b0 = a0 + v as u32;
            // both sides visible (seen from inside the ring)
            idx.extend_from_slice(&[a0, b0, a0 + 1, a0 + 1, b0, b0 + 1, a0, a0 + 1, b0, a0 + 1, b0 + 1, b0]);
        }
    }
    let mut m = Mesh::new(PrimitiveTopology::TriangleList, RenderAssetUsages::RENDER_WORLD);
    let normals = vec![[0.0f32, 1.0, 0.0]; pos.len()];
    m.insert_attribute(Mesh::ATTRIBUTE_POSITION, pos);
    m.insert_attribute(Mesh::ATTRIBUTE_NORMAL, normals);
    m.insert_attribute(Mesh::ATTRIBUTE_COLOR, col);
    m.insert_attribute(Mesh::ATTRIBUTE_UV_0, rise);
    m.insert_indices(Indices::U32(idx));
    let haze = lin("e2d6c8");
    commands.spawn((Mesh3d(meshes.add(m)), MeshMaterial3d(mtns.add(MountainMaterial { haze, amt: Vec4::new(0.64, 0.0, 0.0, 0.0) })), bevy::light::NotShadowCaster));
}

fn follow_camera(cam: Query<&Transform, (With<Camera3d>, Without<SkyDome>)>, mut dome: Query<&mut Transform, With<SkyDome>>) {
    let (Ok(c), Ok(mut d)) = (cam.single(), dome.single_mut()) else { return };
    d.translation = c.translation;
}

fn tick(time: Res<Time>, q: Query<&MeshMaterial3d<SkyMaterial>>, mut skies: ResMut<Assets<SkyMaterial>>) {
    for h in &q {
        if let Some(mut m) = skies.get_mut(&h.0) {
            m.sun.w = time.elapsed_secs();
        }
    }
}
